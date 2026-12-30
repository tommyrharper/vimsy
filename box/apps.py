"""Players' Android apps: the builder makes an APK of the source a player sends, the gate keeps it, and whoever
holds its link can install it. Also what the gate and the desk share."""

from __future__ import annotations

import base64
import hashlib
import http.client
import io
import json
import os
import re
import resource
import secrets
import socket
import socketserver
import subprocess
import sys
import tarfile
import threading
import time
from collections.abc import Iterator
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

BUILDER = os.environ.get("BUILDER_HOST", "builder")
APPS = Path(os.environ.get("BOX_APPS", "/apps"))
INDEX = APPS / "apps.json"
NAME = re.compile(r"[a-z0-9][a-z0-9-]{0,39}")
LINK = re.compile(r"/a/([a-z2-7]{16})/(?:([a-z0-9][a-z0-9-]{0,39})\.apk)?")
PLAYER = re.compile(r"[A-Za-z0-9_-]{1,64}")  # it names a folder
BODY, UNPACKED, MEMBERS = 5 * 2**20, 20 * 2**20, 2000  # the builder's own limits
LARGEST = 16 * 2**20  # an APK
QUEUE = 64 * 1024  # bytes that wait in a socket for a slow reader: they count as the container's memory
EACH, HOURLY = 3, 20  # apps, and builds an hour, for one player
APK = b', "apk": "'  # the last member of the builder's answer; inside its log the quotes would be escaped
WORD = "assets/lighthouse.txt"
WORDS = ("anchor", "barnacle", "beacon", "compass", "coral", "current", "dolphin", "driftwood", "harbour", "herring",
         "island", "kelp", "lagoon", "lantern", "lobster", "mast", "oyster", "pebble", "pelican", "puffin", "rudder",
         "sail", "seal", "shell", "squid", "starfish", "storm", "tide", "walrus", "whale")  # fmt: skip
PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="dark">
<title>@APP@</title>
<style>
* { box-sizing: border-box }
body { margin: 0 auto; max-width: 30rem; padding: 3rem 1.25rem; background: #10151f; color: #dfe6f0;
  font: 1.0625rem/1.5 system-ui, sans-serif }
h1 { margin: 0; font-size: 2rem; line-height: 1.2; overflow-wrap: anywhere }
p { margin: .25rem 0 2rem; color: #9fb0c6 }
a { display: block; padding: 1.1rem; border-radius: .9rem; background: #ffd787; color: #10151f;
  font-size: 1.375rem; font-weight: 700; text-align: center; text-decoration: none }
a:active { background: #ffe5b0 }
a:focus-visible { outline: 3px solid #fff; outline-offset: 3px }
h2 { margin: 2.5rem 0 .5rem; font-size: 1.0625rem }
ul { margin: 0; padding-left: 1.2rem; color: #c3cfdf }
li { margin: .6rem 0 }
</style>
<h1>@APP@</h1>
<p>Build @BUILD@</p>
<a href="@APP@.apk">Install</a>
<h2>On a Samsung phone</h2>
<ul>
<li>The browser asks once to allow installs from it. Allow it.</li>
<li>If Auto Blocker stops it: Settings &gt; Security and privacy &gt; Auto Blocker, off. Then try again.</li>
<li>Play Protect may ask to scan the app, or say its developer is unknown. Install anyway.</li>
</ul>
</html>
"""

building = threading.Lock()
recent: dict[str, list[float]] = {}  # when each player's builds of the last hour began
made: dict[str, dict] = {}  # "<player>/<app>": its code and its last build; changed only while building


class Refused(Exception):
    def __init__(self, status: int, why: str):
        self.status, self.why = status, why


class Server(ThreadingHTTPServer):
    """Serves so many at once, and hangs up on the rest."""

    request_queue_size = 128

    def __init__(self, address: str | tuple[str, int], handler: type[BaseHTTPRequestHandler], callers: int):
        self.places = threading.Semaphore(callers)
        super().__init__(address, handler)  # type: ignore[arg-type]

    def server_bind(self) -> None:
        self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_SNDBUF, QUEUE)  # whoever it accepts has the same
        socketserver.TCPServer.server_bind(self)  # HTTPServer's looks its own name up, which a socket file has not

    def process_request(self, request, client_address) -> None:
        if not self.places.acquire(blocking=False):
            return self.shutdown_request(request)
        try:
            super().process_request(request, client_address)
        except BaseException:  # no thread to give it back
            self.places.release()
            raise

    def process_request_thread(self, request, client_address) -> None:
        try:
            super().process_request_thread(request, client_address)
        finally:
            self.places.release()


def load() -> None:
    if INDEX.exists():
        made.update(json.loads(INDEX.read_text()))


def save() -> None:
    new = INDEX.with_suffix(".new")
    with new.open("w") as out:
        json.dump(made, out)
        out.flush()
        os.fsync(out.fileno())
    new.replace(INDEX)


@contextmanager
def turn(player: str, app: str) -> Iterator[None]:
    """The builder, for one build of this player's."""
    if not PLAYER.fullmatch(player):
        raise Refused(502, "The game's server gave the Lighthouse a strange answer.")
    if not building.acquire(blocking=False):
        raise Refused(503, "The builder is busy with another app. Try again in a minute.")
    try:
        now = time.monotonic()
        times = recent[player] = [t for t in recent.get(player, []) if now - t < 3600]
        if len(times) >= HOURLY:
            raise Refused(429, f"That is {HOURLY} builds in an hour. Have a break, then try again.")
        if f"{player}/{app}" not in made and sum(key.startswith(player + "/") for key in made) >= EACH:
            raise Refused(403, f"The Lighthouse keeps {EACH} apps for each player, and you have {EACH} already.")
        times.append(now)
        yield
    finally:
        building.release()


def alias(player: str, app: str) -> str:
    """The builder keeps a signing key for each name it hears, and two players may both have a "hello"."""
    return hashlib.sha256(f"{player}/{app}".encode()).hexdigest()[:40]


def build(player: str, app: str, source: bytes) -> dict:
    """One build, inside turn(). `code` is there when it worked."""
    key = f"{player}/{app}"
    old = made.get(key) or {"code": base64.b32encode(secrets.token_bytes(10)).decode().lower(), "build": 0}
    number, word = old["build"] + 1, secrets.choice(WORDS)
    answer = {"ok": False, "log": "", "build": number, "word": word}
    try:
        packed = subprocess.run([sys.executable, "-I", __file__, word], input=source, capture_output=True, timeout=30)
    except subprocess.TimeoutExpired:
        return answer | {"log": "The source took too long to unpack.\n"}
    if packed.returncode:
        return answer | {"log": packed.stderr.decode(errors="replace")[-2000:]}
    conn = http.client.HTTPConnection(BUILDER, 8080, timeout=400)  # two of the agents' builds may go first
    try:
        conn.request("POST", "/build", packed.stdout, {"X-App": alias(player, app), "X-Version": str(number)})
        r = conn.getresponse()
        head, found, apk = r.read(2**19).partition(APK)
        if r.status == 413:
            raise Refused(413, "The app is too large for the builder.")
        if r.status != 200:
            raise ValueError(f"the builder answered {r.status}")
        said = json.loads(head + b"}" if found else head)
        answer["log"] = said["log"]
        if not said["ok"]:
            return answer
        folder = APPS / player
        folder.mkdir(exist_ok=True)
        new = folder / f"{app}.new"
        fits = receive(new, apk, r, said["sha256"])
        # an app too large still takes one of the player's places: the builder now holds a key for it
        made[key] = old | ({"build": number} if fits else {})
        save()
        if not fits:
            new.unlink()
            answer["log"] += f"The app came out larger than {LARGEST >> 20} MB, so the Lighthouse did not keep it.\n"
            return answer
        new.replace(folder / f"{app}.apk")
    except (OSError, http.client.HTTPException, ValueError, KeyError) as e:
        print(f"build: {e!r}", flush=True)
        raise Refused(502, "The builder is not answering right now. Try again in a minute.") from None
    finally:
        conn.close()
    return answer | {"ok": True, "code": old["code"]}


def receive(file: Path, piece: bytes, r: http.client.HTTPResponse, sha256: str) -> bool:
    """Writes the APK, which arrives in base64, a piece at a time. False: it is too large."""
    digest = hashlib.sha256()
    with file.open("wb") as out:
        while len(piece) >= 4:  # what ends the JSON is shorter
            whole = len(piece) // 4 * 4
            data = base64.b64decode(piece[:whole])
            digest.update(data)
            out.write(data)
            if out.tell() > LARGEST:
                return False
            piece = piece[whole:] + r.read(2**18)
    if digest.hexdigest() != sha256:
        raise ValueError("the APK arrived damaged")
    return True


def find(code: str, name: str | None) -> tuple[str, int, Path] | None:
    """The app behind a link: its name, its last build and its APK."""
    for key, app in list(made.items()):
        if app["code"] == code:
            title = key.split("/")[1]
            file = APPS / f"{key}.apk"
            return (title, app["build"], file) if name in (None, title) and file.is_file() else None
    return None


def page(app: str, number: int) -> str:
    return PAGE.replace("@APP@", app).replace("@BUILD@", str(number))


def qr(url: str) -> str:
    try:
        return subprocess.run(["qrencode", "-t", "ANSIUTF8", "-m", "2", url], capture_output=True, check=True, timeout=5).stdout.decode()
    except (OSError, subprocess.SubprocessError, ValueError):
        return ""


def pack(word: str) -> None:
    """Run as a program of its own: the source comes in, and goes out with the word in it. What a hostile tarball
    does to its reader then ends with this process, its memory limit and its timeout."""
    resource.setrlimit(resource.RLIMIT_AS, (96 * 2**20, 96 * 2**20))
    left = UNPACKED - len(word)
    try:
        with (tarfile.open(fileobj=sys.stdin.buffer, mode="r|gz") as old,
              tarfile.open(fileobj=sys.stdout.buffer, mode="w|gz") as new):  # fmt: skip
            for count, member in enumerate(old, 1):
                if count >= MEMBERS:
                    sys.exit(f"The app has too many files: the builder takes {MEMBERS}.")
                if not 0 <= member.size <= left:
                    sys.exit(f"The app is larger than {UNPACKED >> 20} MB unpacked.")
                left -= member.size
                if member.isdir() or "/".join(p for p in member.name.split("/") if p not in ("", ".")) == WORD:
                    continue
                copy = tarfile.TarInfo(member.name)
                if member.isfile():
                    copy.size = member.size
                else:  # a link or a device: the builder names it when it says no
                    copy.type, copy.linkname = member.type, member.linkname
                new.addfile(copy, old.extractfile(member) if member.isfile() else None)
            mine = tarfile.TarInfo(WORD)
            mine.size = len(word)
            new.addfile(mine, io.BytesIO(word.encode()))
    except Exception:
        sys.exit("The source did not arrive as a gzip tarball that can be unpacked.")


if __name__ == "__main__":
    pack(sys.argv[1])
