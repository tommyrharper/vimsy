"""A stand-in for LifeOS's runner: keeps the last job it was sent in job.json, and says of all of them what the
test wrote in the file mode: working, over, refuse (it takes no new one, and quotes the prompt) or lost (it takes one, and hangs up)."""

import json
import socket
import socketserver
from http.server import BaseHTTPRequestHandler
from pathlib import Path

HERE = Path("/run/lifeos")
jobs: list[str] = []


class Runner(BaseHTTPRequestHandler):
    def mode(self) -> str:
        file = HERE / "mode"
        return file.read_text().strip() if file.exists() else "working"

    def reply(self, status: int, what: object) -> None:
        body = json.dumps(what).encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        assert self.path == "/api/jobs"
        self.reply(200, [{"id": job, "status": "done" if self.mode() == "over" else "running"} for job in jobs])

    def do_POST(self) -> None:
        assert self.path == "/api/jobs"
        body = self.rfile.read(int(self.headers["Content-Length"]))
        if self.mode() == "refuse":
            return self.reply(400, {"error": f"Command {json.loads(body)['prompt']} failed"})
        (HERE / "job.json").write_bytes(body)
        jobs.append(f"job-{len(jobs) + 1}")
        if self.mode() == "lost":
            self.close_connection = True
            return
        self.reply(200, {"id": jobs[-1], "status": "running"})

    def log_message(self, format: str, *args: object) -> None:
        pass


class Server(socketserver.ThreadingMixIn, socketserver.TCPServer):
    address_family = socket.AF_UNIX


(HERE / "runner.sock").unlink(missing_ok=True)
Server(str(HERE / "runner.sock"), Runner).serve_forever()  # type: ignore[arg-type]
