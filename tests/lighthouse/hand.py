"""Run in the gate for tests/lighthouse.sh: what the gate hands to the desk, for players it could speak for.

tarballs: every bad one is refused in words; full: slow uploads take every place, and the port still answers; launch <player>; ended <player> <words>: their run fails for that reason."""

import contextlib
import http.client
import io
import json
import select
import socket
import sys
import tarfile
import time

MANIFEST = '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="app.x"><application /></manifest>'
GOOD = {"BRIEF.md": "# For: a walrus", "AndroidManifest.xml": MANIFEST, "src/X.java": "package app.x; class X {}"}


class Desk(http.client.HTTPConnection):
    def connect(self):
        self.sock = socket.socket(socket.AF_UNIX)
        self.sock.connect("/hatch/desk.sock")


def ask(method, path, player, body=None, **more):
    conn = Desk("desk")
    headers = {"X-Player": player, "X-User": "robin", "X-App": "walrus", "X-Commit": "a" * 40} | more
    conn.request(method, path, body, headers)
    r = conn.getresponse()
    return r.status, r.read().decode()


def tarball(files, *more):
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode="w:gz") as tar:
        for name, text in files.items():
            entry = tarfile.TarInfo(name)
            entry.size = len(text)
            tar.addfile(entry, io.BytesIO(text.encode()))
        for entry in more:
            tar.addfile(entry, io.BytesIO(bytes(entry.size)))
    return out.getvalue()


def special(name, kind, link="", size=0):
    entry = tarfile.TarInfo(name)
    entry.type, entry.linkname, entry.size = kind, link, size
    return entry


def tarballs():
    big = special("assets/big", tarfile.REGTYPE, size=21 * 2**20)
    for body, words in (
        (tarball(GOOD, special("src/link", tarfile.SYMTYPE, "/etc/passwd")), "src/link is a link"),
        (tarball(GOOD, special("src/hard", tarfile.LNKTYPE, "BRIEF.md")), "src/hard is a link"),
        (tarball(GOOD, special("pipe", tarfile.FIFOTYPE)), "pipe is a link or a special file"),
        (tarball(GOOD, special("null", tarfile.CHRTYPE)), "null is a link or a special file"),
        (tarball(GOOD | {"../x": "x"}), "'../x'"),
        (tarball(GOOD | {"src/../../x": "x"}), "'src/../../x'"),
        (tarball(GOOD | {"/runs/x": "x"}), "'/runs/x'"),
        (tarball(GOOD | {".git/config": "x"}), "'.git/config'"),
        (tarball(GOOD | {"src/.GIT/config": "x"}), "'src/.GIT/config'"),
        (tarball(GOOD | {"reference/x": "x"}), "folder called reference"),
        (tarball(GOOD | {f"assets/{i}": "" for i in range(2000)}), "too many files and folders"),
        (tarball(GOOD | {f"src/{i}/a/b/c": "" for i in range(600)}), "too many files and folders"),
        (tarball(GOOD | {"a/" * 12 + "x": "x"}), "too deep"),
        (tarball(GOOD, big), "too large"),
        (tarball({"src/X.java": "x"}), "no BRIEF.md"),
        (b"not a tarball", "in one piece"),
        (tarball(GOOD)[:-40], "in one piece"),
    ):
        status, said = ask("POST", "/agent", "other", body)
        assert status == 400 and words in said, (words, status, said)
    for more in ({"X-Player": "../x"}, {"X-User": "../x"}, {"X-App": "../x"}, {"X-Commit": "HEAD"}):
        assert ask("POST", "/agent", "other", tarball(GOOD), **more)[0] == 400, more
    assert ask("POST", "/agent", "other", bytes(5 * 2**20 + 1))[0] == 413
    assert ask("GET", "/run", "other")[0] == 404, "a refused launch left something behind"


def full():
    slow = []
    for _ in range(40):
        conn = Desk("desk")
        conn.connect()
        with contextlib.suppress(OSError):  # hung up on
            conn.sock.sendall(b"POST /agent HTTP/1.1\r\nHost: x\r\nX-Player: ../x\r\nContent-Length: 1000\r\n\r\nx")
        slow.append(conn.sock)
    time.sleep(1)
    closed = select.select(slow, [], [], 0)[0]
    assert len(closed) == 8, len(closed)
    start, port = time.monotonic(), http.client.HTTPConnection("desk", 8081, timeout=10)
    port.request("POST", "/mcp", '{"jsonrpc": "2.0", "method": "ping", "id": 1}')
    assert json.loads(port.getresponse().read())["result"] == {} and time.monotonic() - start < 3, "the port is slow to answer"
    for sock in slow:
        sock.close()


def launch(player):
    status, said = ask("POST", "/agent", player, tarball(GOOD | {f"assets/{i}": "" for i in range(1985)}))
    assert status == 200, (status, said)


def ended(player, words):
    run = {}
    for _ in range(40):
        run = json.loads(ask("GET", "/run", player)[1])
        if run["state"] != "running":
            break
        time.sleep(1)
    assert run["state"] == "failed" and words in run["reason"], run


globals()[sys.argv[1]](*sys.argv[2:])
