"""The Lighthouse's gate. A player's ssh arrives inside HTTPS, as a GET /ssh that upgrades: the gate asks
the game's server whose token it carries, puts their public key where the box reads it, and joins the two.
It also shows what players publish from the box (/u/<name>/), boxed in so that a page cannot act as
whoever looks at it, and takes their Android apps to the builder (apps.py)
and to the desk, where an AI agent works on them (desk.py)."""

from __future__ import annotations

import base64
import hashlib
import http.client
import json
import os
import re
import shutil
import socket
import threading
import time
import urllib.error
import urllib.request
from collections.abc import Callable, Iterator
from contextlib import ExitStack, closing, suppress
from http.server import BaseHTTPRequestHandler
from pathlib import Path
from types import SimpleNamespace
from urllib.parse import urlsplit

import apps
from apps import Refused, Server

CENTRAL = os.environ.get("VIMSY_CENTRAL", "").rstrip("/")  # the game's server: it knows the players
BOX, PAGES, SSH = os.environ.get("BOX_HOST", "sshd"), 8080, 22
URL = os.environ.get("BOX_URL", "").rstrip("/")  # the gate's public address; empty: the one a request came to
DESK = Path("/hatch/desk.sock")
KEYS = Path(os.environ.get("BOX_KEYS", "/keys"))  # the box reads it and cannot write it
USER = re.compile(r"[a-z][a-z0-9]{0,15}")
KEY = re.compile(r"(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(?:256|384|521)) [A-Za-z0-9+/]{40,1100}={0,2}")
TUNNELS, EACH = 40, 4  # open at once: in all, and for one player
IDLE = 300  # seconds of silence that end a tunnel; ssh on both ends speaks every 30
AGAIN = 60  # seconds after which the game's server is asked again whether who sits in a tunnel may be there
CALLERS = 200  # served at once; a tunnel takes a second thread, and the container has 256
HEAD, DRAIN = 32 * 1024, 10  # bytes of a request before its body, and seconds a refused one's body is read for
PAGE, SMALL = 5 * 2**20, 64 * 1024
BIG, WAIT = 8, 5  # pages over SMALL in memory at once, and seconds one more waits
# a published page gets no cookies, no storage and no way to call out: it is a stranger's page on this domain
BOXED = "sandbox allow-scripts; default-src 'self' data: 'unsafe-inline'; connect-src 'none'; form-action 'none'"
PLAIN = "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"

lock = threading.Lock()
big = threading.BoundedSemaphore(BIG)
tunnels: dict[str, int] = {}
host: dict = {"at": 0.0, "print": ""}


def who(token: str) -> dict:
    """The player a token belongs to, as the game's server knows them."""
    ask = urllib.request.Request(CENTRAL + "/api/v1/me", headers={"Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(ask, timeout=8) as r:
            me = json.loads(r.read(65536))
    except urllib.error.HTTPError as e:
        if e.code == 401:
            raise Refused(401, "The Lighthouse does not know this game. Is it still joined to its server?") from None
        raise Refused(502, "The Lighthouse cannot ask the game's server who you are right now.") from None
    except (OSError, ValueError):
        raise Refused(502, "The Lighthouse cannot reach the game's server right now.") from None
    user, key = me.get("user") or "", me.get("key") or ""
    if me.get("lighthouse") is not True:
        raise Refused(403, "The keeper has not let you in yet.")
    if not USER.fullmatch(user):
        raise Refused(409, "The Lighthouse does not know your name yet. Play a little, then come back.")
    if not KEY.fullmatch(key):
        raise Refused(409, "The Lighthouse has no key of yours yet. In the game's terminal, type: sendkey")
    return {"id": str(me.get("id")), "user": user, "key": key}


def box(method: str, path: str, most: int = SMALL) -> tuple[http.client.HTTPResponse, bytes]:
    """What the box's pages answer."""
    try:
        with closing(http.client.HTTPConnection(BOX, PAGES, timeout=10)) as conn:
            conn.request(method, path)
            r = conn.getresponse()
            data = r.read(most + 1)
    except (OSError, http.client.HTTPException):
        raise Refused(502, "The Lighthouse is dark right now.") from None
    if len(data) > most:
        raise Refused(502, "The Lighthouse could not show that.")
    return r, data


class Desk(http.client.HTTPConnection):
    """HTTP to the desk, over its socket."""

    def connect(self) -> None:
        self.sock = socket.socket(socket.AF_UNIX)
        self.sock.settimeout(self.timeout)
        self.sock.connect(str(DESK))


def hand_over(user: str, key: str) -> None:
    """The key goes where the box's sshd looks, and the box makes the account when it sees the file."""
    file, line = KEYS / user, key + "\n"
    try:
        if file.read_text() == line:
            return
    except OSError:
        pass
    tmp = KEYS / f".{user}.{threading.get_ident()}"
    tmp.write_text(line)
    tmp.chmod(0o644)
    tmp.replace(file)


def ready(user: str) -> bool:
    end = time.monotonic() + 8
    while time.monotonic() < end:
        with suppress(Refused):
            if box("GET", f"/ready/{user}")[0].status == 200:
                return True
        time.sleep(0.2)
    return False


def fingerprint() -> str:
    """The box's host key as ssh shows it, for a player to tell the Lighthouse from a stranger."""
    with lock:
        if time.monotonic() - host["at"] < 15:
            return host["print"]
    try:
        r, data = box("GET", "/hostkey")
        blob = base64.b64decode(data.split()[1]) if r.status == 200 else b""
    except (Refused, ValueError, IndexError):
        blob = b""
    found = "SHA256:" + base64.b64encode(hashlib.sha256(blob).digest()).decode().rstrip("=") if blob else ""
    with lock:
        host.update(at=time.monotonic(), print=found)
    return found


def join(a: socket.socket, first, b: socket.socket, still: Callable[[], bool]) -> None:
    """Bytes both ways until either side is done or `still` says no. `first` holds what the player sent along
    with the request."""

    def up() -> None:
        try:
            while data := first.read1(65536):
                b.sendall(data)
        except OSError:
            pass
        try:
            b.shutdown(socket.SHUT_WR)
        except OSError:
            pass

    thread = threading.Thread(target=up, daemon=True)
    thread.start()
    asked = time.monotonic()
    try:
        while data := b.recv(65536):
            if time.monotonic() - asked > AGAIN:
                if not still():
                    break
                asked = time.monotonic()
            a.sendall(data)
    except OSError:
        pass
    for s in (a, b):
        try:
            s.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass
    thread.join(5)


class Gate(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version, sys_version = "lighthouse", ""
    disable_nagle_algorithm = True
    timeout = 30
    left = 0  # of a request's body, not read yet

    def handle(self) -> None:
        try:
            super().handle()
        except ConnectionError:
            pass  # the reader hung up

    def log_message(self, format: str, *args: object) -> None:
        pass

    def parse_request(self) -> bool:
        """All header lines together have a limit here: http.server takes a hundred of 64 KB each."""
        rfile, left = self.rfile, HEAD

        def readline(_: int) -> bytes:
            nonlocal left
            line = rfile.readline(left + 1)
            left -= len(line)
            if left < 0:
                raise http.client.LineTooLong("header")
            return line

        self.rfile = SimpleNamespace(readline=readline)
        try:
            return super().parse_request()
        finally:
            self.rfile = rfile

    def answer(self, status: int, body: bytes | str = b"", kind: str = "text/plain; charset=utf-8", **headers: str) -> None:
        body = body.encode() if isinstance(body, str) else body
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", headers.pop("Content_Length", str(len(body))))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        if self.close_connection:
            headers["Connection"] = "close"
        for k, v in headers.items():
            self.send_header(k.replace("_", "-"), v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def do_HEAD(self) -> None:
        self.do_GET()

    def do_GET(self) -> None:
        if "Transfer-Encoding" in self.headers or any(n.strip() != "0" for n in self.headers.get_all("Content-Length", [])):
            self.close_connection = True  # nobody reads that body here, and it must not pass for the next request
        path = urlsplit(self.path).path
        try:
            if path == "/healthz":
                self.answer(200, "ok\n")
            elif path == "/info":
                found = fingerprint()
                self.answer(200 if found else 503, json.dumps({"fingerprint": found}), "application/json",
                            Access_Control_Allow_Origin="*")  # fmt: skip
            elif path == "/ssh" and self.command == "GET":
                self.tunnel()
            elif path.startswith("/u/"):
                self.page(path)
            elif path.startswith("/a/"):
                self.app(path)
            elif path in ("/run", "/run/tree") and self.command == "GET":
                self.desk(self.path)
            else:
                self.answer(404, "Nothing here.\n")
        except Refused as e:
            self.answer(e.status, e.why + "\n")

    def do_POST(self) -> None:
        self.close_connection = True  # what is left of a body must not pass for the next request
        size = self.headers.get("Content-Length", "")
        self.left = int(size) if re.fullmatch("[0-9]{1,12}", size) else 0
        try:
            path = urlsplit(self.path).path
            if path == "/build":
                self.build(bool(size))
            elif path == "/agent":
                self.agent(bool(size))
            else:
                raise Refused(404, "Nothing here.")
        except Refused as e:
            for _ in self.body(DRAIN):  # a player still sending would see a broken pipe, not the answer
                pass
            self.answer(e.status, e.why + "\n", Connection="close")

    def body(self, seconds: float = 60) -> Iterator[bytes]:
        """The body as it comes, for so long at most: one player's slow line holds the builder up for all."""
        end = time.monotonic() + seconds
        while self.left > 0 and time.monotonic() < end and (piece := self.rfile.read1(min(self.left, 65536))):
            self.left -= len(piece)
            yield piece

    def player(self) -> dict:
        got = self.headers.get("Authorization", "")
        return who(got[7:].strip() if got.startswith("Bearer ") else "")

    def still(self) -> bool:
        """Whether the player may stay. A game's server that does not answer throws nobody out."""
        try:
            self.player()
        except Refused as e:
            return e.status not in (401, 403)
        return True

    def build(self, sized: bool) -> None:
        me, app = self.player(), self.headers.get("X-App", "")
        if not sized:
            raise Refused(411, "Content-Length is required.")
        if self.left > apps.BODY:
            raise Refused(413, f"The app is too large: {apps.BODY >> 20} MB at most, packed.")
        if not apps.NAME.fullmatch(app):
            raise Refused(400, "An app's name has small letters, digits and dashes, 40 at most.")
        base = self.base()
        with apps.turn(me["id"], app):
            source = b"".join(self.body())
            if self.left:
                raise Refused(408, "The app did not arrive in time. Try again.")
            made = apps.build(me["id"], app, source)
        code = made.pop("code", "")
        url = f"{base}/a/{code}/" if code else ""
        self.answer(200, json.dumps(made | {"url": url, "qr": apps.qr(url) if url else ""}), "application/json", Connection="close")

    def agent(self, sized: bool) -> None:
        if not sized:
            raise Refused(411, "Content-Length is required.")
        if self.left > apps.BODY:
            raise Refused(413, f"Your app is too large: {apps.BODY >> 20} MB at most, packed.")
        self.desk("/agent", X_App=self.headers.get("X-App", ""), X_Commit=self.headers.get("X-Commit", ""), Content_Length=str(self.left))

    def desk(self, path: str, **headers: str) -> None:
        """Passes a player's request on to the desk, which takes the gate's word for who they are."""
        me = self.player()
        if not DESK.exists():
            raise Refused(503, "This Lighthouse has no agent.")
        headers |= {"X_Player": me["id"], "X_User": me["user"]}
        conn = Desk("desk", timeout=180)  # a launch waits for the agent to wake
        try:
            conn.request(self.command, path, self.body() if headers.get("Content_Length") else None,
                         {k.replace("_", "-"): v for k, v in headers.items()})  # fmt: skip
            if self.left:
                raise Refused(408, "Your app did not arrive in time. Try again.")
            r = conn.getresponse()
            more = {k.replace("-", "_"): v for k, v in r.getheaders() if k.startswith("X-") or k == "Content-Length"}
            if self.command == "POST":
                more["Connection"] = "close"
        except (OSError, http.client.HTTPException):
            conn.close()
            raise Refused(502, "The agent's desk is not answering right now. Try again in a minute.") from None
        except Refused:
            conn.close()  # the desk need not wait for the rest
            raise
        with closing(conn):
            self.answer(r.status, kind=r.headers["Content-Type"], **more)
            shutil.copyfileobj(r, self.wfile)

    def base(self) -> str:
        host = self.headers.get("Host", "")
        if not URL and not re.fullmatch(r"[A-Za-z0-9.:\[\]-]{1,255}", host):
            raise Refused(400, "Which address did you come to?")
        return URL or ("https://" if self.headers.get("X-Forwarded-Proto") == "https" else "http://") + host

    def app(self, path: str) -> None:
        link = apps.LINK.fullmatch(path)
        found = apps.find(link[1], link[2]) if link else None
        if not link or not found:
            raise Refused(404, "Nothing here.")
        name, number, file = found
        if not link[2]:
            return self.answer(200, apps.page(name, number), "text/html; charset=utf-8",
                               Content_Security_Policy=PLAIN, Referrer_Policy="no-referrer")  # fmt: skip
        with file.open("rb") as apk:  # never whole in memory: many may fetch at once
            self.answer(200, kind="application/vnd.android.package-archive", Content_Length=str(os.fstat(apk.fileno()).st_size),
                        Content_Disposition=f'attachment; filename="{name}.apk"', Referrer_Policy="no-referrer")  # fmt: skip
            if self.command != "HEAD":
                shutil.copyfileobj(apk, self.wfile)

    def page(self, path: str) -> None:
        with ExitStack() as after:  # a large page stays in memory until its reader has it all
            r, data = box("HEAD", path)
            if self.command == "GET":
                size = r.headers.get("Content-Length", "")
                large = not size.isdecimal() or int(size) > SMALL
                if large:  # nothing of it is asked for before there is a place: what waits in a socket is memory too
                    if not big.acquire(timeout=WAIT):
                        raise Refused(503, "The Lighthouse is busy. Try again in a moment.")
                    after.callback(big.release)
                r, data = box("GET", path, PAGE if large else SMALL)
            if r.status not in (200, 301, 404, 413):
                raise Refused(502, "The Lighthouse could not show that.")
            more = {"Location": r.headers["Location"]} if r.status == 301 and "Location" in r.headers else {}
            if self.command == "HEAD" and "Content-Length" in r.headers:
                more["Content_Length"] = r.headers["Content-Length"]
            self.answer(r.status, data, r.headers.get("Content-Type", "application/octet-stream"),
                        Content_Security_Policy=BOXED, Referrer_Policy="no-referrer", **more)  # fmt: skip

    def tunnel(self) -> None:
        if self.headers.get("Upgrade", "").lower() != "ssh":
            raise Refused(426, "This door is for ssh.")
        me = self.player()
        with lock:
            if sum(tunnels.values()) >= TUNNELS or tunnels.get(me["id"], 0) >= EACH:
                raise Refused(429, "Too many doors to the Lighthouse are open at once. Close one and try again.")
            tunnels[me["id"]] = tunnels.get(me["id"], 0) + 1
        try:
            hand_over(me["user"], me["key"])
            if not ready(me["user"]):
                raise Refused(503, "The Lighthouse is still waking up. Try again in a moment.")
            try:
                inner = socket.create_connection((BOX, SSH), timeout=5)
            except OSError:
                raise Refused(503, "The Lighthouse is dark right now. Try again in a moment.") from None
            with inner:
                self.send_response(101)
                self.send_header("Connection", "Upgrade")
                self.send_header("Upgrade", "ssh")
                self.end_headers()
                self.close_connection = True
                for s in (self.connection, inner):
                    s.settimeout(IDLE)
                join(self.connection, self.rfile, inner, self.still)
        finally:
            with lock:
                tunnels[me["id"]] -= 1
                if not tunnels[me["id"]]:
                    del tunnels[me["id"]]


def main() -> None:
    if not CENTRAL:
        raise SystemExit("VIMSY_CENTRAL is not set: the address of the game's server")
    KEYS.mkdir(parents=True, exist_ok=True)
    apps.APPS.mkdir(parents=True, exist_ok=True)
    apps.load()
    Server((os.environ.get("BIND", "0.0.0.0"), int(os.environ.get("PORT", "8080"))), Gate, CALLERS).serve_forever()


if __name__ == "__main__":
    main()
