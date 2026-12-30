"""The Lighthouse's box, inside its sandbox: an account for every key the gate hands over, sshd,
the pages players publish, and a copy of each home that outlives a restart."""

from __future__ import annotations

import grp
import hashlib
import io
import mimetypes
import os
import pwd
import re
import select
import shutil
import signal
import socketserver
import stat
import subprocess
import sys
import tarfile
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from urllib.parse import unquote, urlsplit

KEYS = Path("/keys")  # one file per player, named as their login: the gate alone writes here
KEEP = Path("/keep")  # what outlives a restart: the host key and a copy of each home
HOME = Path("/home")
READY = Path("/run/ready")  # a file per account that is whole
HOSTKEY = KEEP / "ssh_host_ed25519_key"
USER = re.compile(r"[a-z][a-z0-9]{0,15}")
COPY = 8 * 2**20  # a home larger than this is not kept
PAGE = 5 * 2**20  # nor is a larger file shown
EVERY = 60  # seconds between copies


def log(*words: object) -> None:
    print(*words, file=sys.stderr, flush=True)


def become(user: pwd.struct_passwd) -> None:
    os.setgroups([user.pw_gid])
    os.setgid(user.pw_gid)
    os.setuid(user.pw_uid)
    os.umask(0o022)


def run_as(user: pwd.struct_passwd, work) -> int:
    """Do the work in a child that is the player, so the system holds it to what they may touch."""
    pid = os.fork()
    if pid:
        return pid
    code = 1
    try:
        become(user)
        work()
        code = 0
    except Exception as e:
        log(f"{user.pw_name}: {e!r}")
    finally:
        os._exit(code)


def make(name: str) -> None:
    """An account and its home: the one kept from before, or a fresh one."""
    home = HOME / name
    try:
        pwd.getpwnam(name)
    except KeyError:
        subprocess.run(["adduser", "-D", "-H", "-s", "/bin/bash", "-G", "players", "-h", str(home), name], check=True)
        # -D leaves the account locked, and sshd turns a locked one away even with the right key
        subprocess.run(["chpasswd", "-e"], input=f"{name}:*\n", text=True, check=True)
    user = pwd.getpwnam(name)
    shutil.rmtree(home, ignore_errors=True)
    home.mkdir(mode=0o700)
    os.chown(home, user.pw_uid, user.pw_gid)
    kept = KEEP / "home" / f"{name}.tar"
    data = kept.read_bytes() if kept.exists() else b""

    def fill() -> None:
        if data:
            with tarfile.open(fileobj=io.BytesIO(data)) as tar:
                tar.extractall(home, filter="tar")
        else:
            shutil.copytree("/etc/skel", home, symlinks=True, dirs_exist_ok=True)

    if os.waitpid(run_as(user, fill), 0)[1]:
        log(f"{name}: the home is not whole")
    os.chmod(home, 0o700)  # the skel's own mode came along with its files
    (READY / name).touch()
    log(f"account {name}" + (" with the home kept from before" if data else ""))


def accounts(system: set[str], failed: set[str]) -> None:
    for entry in os.scandir(KEYS):
        name = entry.name
        if USER.fullmatch(name) and name not in system | failed and not (READY / name).exists():
            try:
                make(name)
            except Exception as e:
                failed.add(name)
                log(f"{name}: no account: {e!r}")


def keep(name: str, last: dict[str, str]) -> None:
    """Copy a home to where it outlives a restart. Read as the player, so a link to a file of someone
    else's stays a link they cannot follow."""
    r, w = os.pipe()

    def pack() -> None:
        os.close(r)
        home = str(HOME / name)
        if not os.access(home, os.R_OK | os.X_OK):
            os._exit(1)  # no copy of a home that cannot be read: an empty one would replace the one kept
        with os.fdopen(w, "wb") as out, tarfile.open(fileobj=out, mode="w|") as tar:
            for folder, folders, files in os.walk(home):
                links = [f for f in folders if os.path.islink(os.path.join(folder, f))]
                for one in [folder] + [os.path.join(folder, f) for f in files + links]:
                    try:
                        tar.add(one, arcname=os.path.relpath(one, home), recursive=False)
                    except OSError:
                        pass  # a file they locked even to themselves is left out

    pid = run_as(pwd.getpwnam(name), pack)
    os.close(w)
    data, whole, end = bytearray(), False, time.monotonic() + 20
    while len(data) <= COPY and time.monotonic() < end:
        if select.select([r], [], [], 1)[0]:
            chunk = os.read(r, 2**16)
            if not chunk:
                whole = True
                break
            data += chunk
    os.close(r)
    if not whole:
        os.kill(pid, signal.SIGKILL)
    if os.waitpid(pid, 0)[1] or not whole:
        if last.get(name) != "":
            log(f"{name}: home not copied (over {COPY >> 20} MB, or unreadable)")
        last[name] = ""
        return
    mark = hashlib.sha256(data).hexdigest()
    if last.get(name) != mark:
        new = KEEP / "home" / f"{name}.tar.new"
        new.write_bytes(data)
        new.replace(KEEP / "home" / f"{name}.tar")
        last[name] = mark


def copies(last: dict[str, str]) -> None:
    for entry in os.scandir(READY):
        try:
            keep(entry.name, last)
        except Exception as e:
            log(f"{entry.name}: home not copied: {e!r}")


class Pages(BaseHTTPRequestHandler):
    """For the gate: what players put in ~/public, whether an account is ready, the host key.
    One process a request, which becomes the player before it opens anything."""

    timeout = 10
    hostkey = b""

    def log_message(self, format: str, *args: object) -> None:
        pass

    def do_GET(self) -> None:
        self.reply(True)

    def do_HEAD(self) -> None:
        self.reply(False)

    def reply(self, body: bool) -> None:
        self.close_connection = True
        signal.alarm(20)  # whatever a player's file does, this process ends
        path = unquote(urlsplit(self.path).path)
        kind, _, rest = path.lstrip("/").partition("/")
        name, _, rest = rest.partition("/")
        player = None
        if kind in ("u", "ready") and USER.fullmatch(name) and (READY / name).exists():
            player = pwd.getpwnam(name)
        become(player or pwd.getpwnam("nobody"))
        if kind == "hostkey":
            return self.send(200, self.hostkey, "text/plain", body)
        if kind == "ready" and player:
            return self.send(200, b"ok\n", "text/plain", body)
        if kind == "u" and player:
            try:
                return self.page(player, path, rest, body)
            except (OSError, ValueError):
                pass
        self.send(404, b"Nothing here.\n", "text/plain", body)

    def page(self, player: pwd.struct_passwd, path: str, rest: str, body: bool) -> None:
        root = os.path.realpath(os.path.join(player.pw_dir, "public"))
        if any(part.startswith(".") for part in rest.split("/")):
            raise ValueError
        file = within(root, os.path.join(root, rest))
        if os.path.isdir(file):
            if not path.endswith("/"):
                self.send_response(301)
                self.send_header("Location", path + "/")
                self.send_header("Content-Length", "0")
                return self.end_headers()
            file = within(root, os.path.join(file, "index.html"))
        with os.fdopen(os.open(file, os.O_RDONLY | os.O_NONBLOCK), "rb") as f:
            if not stat.S_ISREG(os.fstat(f.fileno()).st_mode):
                raise ValueError
            data = f.read(PAGE + 1)
        if len(data) > PAGE:
            return self.send(413, b"Too big to show.\n", "text/plain", body)
        kind = mimetypes.guess_type(file)[0] or "application/octet-stream"
        self.send(200, data, kind, body)

    def send(self, status: int, data: bytes, kind: str, body: bool) -> None:
        self.send_response(status)
        self.send_header("Content-Type", kind + ("; charset=utf-8" if kind.startswith("text/") else ""))
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        if body:
            self.wfile.write(data)


def within(root: str, path: str) -> str:
    """Where a path really leads, links followed, when that is a page: inside `root`, past no name with a leading
    dot. A project copied into public brings its .git and .env along."""
    file = os.path.realpath(path)
    if file != root and not file.startswith(root + os.sep):
        raise ValueError
    if any(part.startswith(".") for part in os.path.relpath(file, root).split(os.sep) if part != os.curdir):
        raise ValueError
    return file


class Forking(socketserver.ForkingMixIn, HTTPServer):
    pass


def pages() -> int:
    pid = os.fork()
    if pid:
        return pid
    try:
        Pages.hostkey = Path(f"{HOSTKEY}.pub").read_bytes()  # read as root: a request's process is not
        Forking(("0.0.0.0", 8080), Pages).serve_forever()
    finally:
        os._exit(1)


def main() -> None:
    # Under runc the accounts and /run outlive a restart, and the homes do not: nobody is whole yet.
    players = grp.getgrnam("players").gr_gid
    system = {u.pw_name for u in pwd.getpwall() if u.pw_gid != players} | {g.gr_name for g in grp.getgrall()}
    os.chmod(KEEP, 0o700)
    (KEEP / "home").mkdir(exist_ok=True)
    shutil.rmtree(READY, ignore_errors=True)
    READY.mkdir(parents=True)
    if not HOSTKEY.exists():
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", str(HOSTKEY)], check=True)
    failed: set[str] = set()
    accounts(system, failed)  # everyone from before, ahead of the first knock
    web = pages()
    sshd = subprocess.Popen(["/usr/sbin/sshd", "-D", "-e"])
    stop: list[int] = []
    signal.signal(signal.SIGTERM, lambda *_: stop.append(1))
    last: dict[str, str] = {}
    due = time.monotonic() + EVERY
    while not stop:
        accounts(system, failed)
        if time.monotonic() >= due:
            copies(last)
            due = time.monotonic() + EVERY
        # this is process 1: whatever a player left running ends up here
        while True:
            try:
                pid = os.waitpid(-1, os.WNOHANG)[0]
            except ChildProcessError:
                pid = 0
            if pid in (web, sshd.pid):
                sys.exit("sshd or the pages stopped")
            if not pid:
                break
        time.sleep(0.3)
    copies(last)
    sshd.terminate()


if __name__ == "__main__":
    main()
