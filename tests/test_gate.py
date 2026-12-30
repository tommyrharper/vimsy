"""The Lighthouse's gate on loopback, the box and the game's server stood in for: who is thrown out of its tunnel,
and callers after its memory or its places. The real ones: tests/lighthouse.sh. Run: python3 tests/test_gate.py"""
import json
import os
import socket
import socketserver
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.request
from contextlib import suppress
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ME = {"id": "ANN234", "user": "ann", "key": "ssh-ed25519 " + "A" * 68, "lighthouse": True}
PAGES = {"/ready/ann": b"", "/u/ann/small": b"small", "/u/ann/big": b"x" * (5 * 2**20 - 1)}
tmp = tempfile.TemporaryDirectory()
os.environ |= {"BOX_HOST": "127.0.0.1", "BOX_KEYS": tmp.name + "/keys", "BOX_APPS": tmp.name + "/apps"}
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "box"))
import gate  # noqa: E402

central = {"status": 200, "me": ME}
asked = []  # of the box


class Stand(BaseHTTPRequestHandler):
    """The box's pages and the game's server in one."""

    def do_GET(self):
        who = self.path == "/api/v1/me"
        body = json.dumps(central["me"]).encode() if who else PAGES[self.path]
        asked.append(self.command)
        self.send_response(central["status"] if who else 200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        with suppress(ConnectionError):
            self.wfile.write(body if self.command == "GET" else b"")

    do_HEAD = do_GET

    def log_message(self, *a): pass


class Echo(socketserver.BaseRequestHandler):
    """The box's sshd."""

    def handle(self):
        while data := self.request.recv(4096):
            self.request.sendall(data)


def start(server) -> int:
    server.daemon_threads = True
    threading.Thread(target=server.serve_forever, args=(0.02,), daemon=True).start()
    return server.server_address[1]


def line(sent: bytes = b"", **more: int) -> socket.socket:
    s = socket.socket()
    s.settimeout(10)
    for name, value in more.items():
        s.setsockopt(socket.SOL_SOCKET, getattr(socket, name), value)
    s.connect(("127.0.0.1", port))
    s.sendall(sent)
    return s


def get(path: str) -> tuple[int, int]:
    """Status and size."""
    try:
        with urllib.request.urlopen(f"http://127.0.0.1:{port}{path}", timeout=10) as r:
            return r.status, len(r.read())
    except urllib.error.HTTPError as e:
        return e.code, len(e.read())


def soon(what: str, f) -> None:
    for _ in range(200):
        with suppress(OSError):
            if f():
                return
        time.sleep(0.02)
    raise AssertionError(what)


def tunnel() -> tuple[socket.socket, object]:
    s = line(b"GET /ssh HTTP/1.1\r\nHost: x\r\nConnection: Upgrade\r\nUpgrade: ssh\r\nAuthorization: Bearer t\r\n\r\n")
    f = s.makefile("rb")
    assert f.readline().split()[1] == b"101"
    while f.readline() != b"\r\n":
        pass
    return s, f


def stay() -> None:
    """A tunnel lives as long as its player may be there, and a game's server that is down throws nobody out."""
    for end in ({"status": 401}, {"me": {**ME, "lighthouse": False}}):
        s, f = tunnel()
        s.sendall(b"one\n")
        assert f.readline() == b"one\n"
        gate.AGAIN = 0
        central.update(status=500)
        s.sendall(b"two\n")
        assert f.readline() == b"two\n"
        central.update({"status": 200, **end})
        s.sendall(b"three\n")
        assert f.readline() == b"", "still in there"
        soon("its place is free", lambda: not gate.tunnels)
        gate.AGAIN = 60
        central.update(status=200, me=ME)


def places() -> None:
    soon("who was served has gone", lambda: not any("process_request" in t.name for t in threading.enumerate()))
    lines = [line() for _ in range(PLACES)]
    assert line().recv(1) == b"", "one too many was let in"
    lines.pop().close()
    soon("a place given back is given again", lambda: get("/healthz") == (200, 3))
    for s in lines:
        s.close()


def memory() -> None:
    s = line(b"GET /healthz HTTP/1.1\r\n" + b"X: %s\r\n" % (b"x" * 1000) * (gate.HEAD // 1005 + 1))
    assert s.makefile("rb").readline().split()[1] == b"431"

    # who never reads the large page they asked for keeps one place of few, until they hang up
    gate.big, gate.WAIT = threading.BoundedSemaphore(1), 0.1
    slow = line(b"GET /u/ann/big HTTP/1.1\r\nHost: x\r\n\r\n", SO_RCVBUF=4096)
    assert slow.recv(8) == b"HTTP/1.1"
    asked.clear()
    assert get("/u/ann/big")[0] == 503 and asked == ["HEAD"], "the box was asked for a page there is no place for"
    assert get("/u/ann/small") == (200, 5)
    slow.close()
    soon("large pages are shown again", lambda: get("/u/ann/big") == (200, len(PAGES["/u/ann/big"])))
    assert get("/u/ann/big")[0] == 200


def refused() -> None:
    """A body nobody wants is read for a while only."""
    gate.DRAIN = 0.2
    s = line(b"POST /none HTTP/1.1\r\nHost: x\r\nContent-Length: 999\r\n\r\n")
    start = time.monotonic()
    for _ in range(4):
        s.sendall(b"x")
        time.sleep(0.1)
    assert s.makefile("rb").readline().split()[1] == b"404" and time.monotonic() - start < 5


if __name__ == "__main__":
    PLACES = 4
    gate.KEYS.mkdir()
    gate.PAGES = start(ThreadingHTTPServer(("127.0.0.1", 0), Stand))
    gate.SSH = start(socketserver.ThreadingTCPServer(("127.0.0.1", 0), Echo))
    gate.CENTRAL = f"http://127.0.0.1:{gate.PAGES}"
    port = start(gate.Server(("127.0.0.1", 0), gate.Gate, PLACES))
    for test in (stay, places, memory, refused):
        test()
    print("ok   gate")
