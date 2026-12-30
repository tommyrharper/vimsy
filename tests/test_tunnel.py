"""What `sendkey` writes into ~/.ssh/config, where ssh takes a stray letter for a command: a server's answer gets there
only when nothing is odd about it. Run: python3 tests/test_tunnel.py"""
import json
import os
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WAY = "https://lighthouse.example:8443/a-b_c"
answer = {}


class Central(BaseHTTPRequestHandler):
    def do_POST(self):
        self.rfile.read(int(self.headers["Content-Length"]))
        body = json.dumps({"ok": True, "ssh": answer}).encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *a): pass


def main() -> None:
    server = HTTPServer(("127.0.0.1", 0), Central)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    with tempfile.TemporaryDirectory() as tmp:
        ssh, home = Path(tmp) / ".ssh", Path(tmp) / ".vimsy"
        ssh.mkdir()
        home.mkdir()
        (ssh / "id_ed25519.pub").write_text("ssh-ed25519 AAAA ann@mac\n")
        (home / "config.json").write_text(json.dumps({"server": "http://127.0.0.1:%s" % server.server_address[1], "token": "t"}))

        def sendkey(**said: object) -> subprocess.CompletedProcess:
            answer.clear()
            answer.update({"user": "ann", "url": WAY, **said})
            return subprocess.run([sys.executable, ROOT / "tunnel.py", "key"], env={"HOME": tmp, "PATH": os.environ["PATH"]},
                                  capture_output=True, text=True, timeout=30)  # fmt: skip

        for odd in ({"url": WAY + "\n  ProxyCommand sh -c id"}, {"url": WAY + "; id"}, {"url": WAY + "$(id)"}, {"url": WAY + "`id`"}, {"url": WAY + "\n"},
                    {"url": WAY + "%h"}, {"url": "-oProxyCommand=id"}, {"url": None}, {"url": ["x"]}, {"user": "ann\n  LocalCommand id"}, {"user": "ann\n"},
                    {"user": "-oProxyCommand=id"}, {"user": "\x1b[2Jann"}, {"user": ""}, {"user": 7}):  # fmt: skip
            got = sendkey(**odd)
            assert got.returncode == 1 and "makes no sense" in got.stderr and not got.stdout, (odd, got)
            assert not (ssh / "config").exists(), odd

        for way in (WAY, "http://127.0.0.1:8081"):  # the second time it is changed where it stands
            got = sendkey(url=way)
            assert got.returncode == 0 and "Over there you are ann." in got.stdout, got
            wrote = (ssh / "config").read_text()
            assert wrote.count("Host lighthouse\n  User ann\n  ProxyCommand python3 ") == 1 and wrote.count(f'tunnel.py" {way}\n') == 1, wrote
    print("ok   tunnel")


if __name__ == "__main__":
    main()
