"""Plays the agent for tests/lighthouse.sh: reads the job the desk sent to the runner, and acts one scene of it."""

import contextlib
import json
import re
import socket
import sys
import threading
import time
import urllib.request

MAIN, PLAN = "src/app/hello/MainActivity.java", "src/app/hello/Plan.java"
JAVA = 'package app.hello;\n\nclass Plan {\n    String name = "zebra"\n}\n'
job = json.load(sys.stdin)
ticket = re.findall(r"^Ticket: (\S+)$", job["prompt"], re.M)[0]


def rpc(method, params=None):
    body = {"jsonrpc": "2.0", "method": method, "params": params or {}, "id": 7}
    ask = urllib.request.Request("http://desk:8081/mcp", json.dumps(body).encode(), {"Content-Type": "application/json"})
    with urllib.request.urlopen(ask, timeout=300) as r:
        said = json.loads(r.read())
    assert said["jsonrpc"] == "2.0" and said["id"] == 7, said
    return said


def call(name, key=None, **given):
    said = rpc("tools/call", {"name": name, "arguments": {"ticket": ticket if key is None else key, **given}})["result"]
    return said["isError"], said["content"][0]["text"]


def yes(name, **given):
    wrong, said = call(name, **given)
    assert not wrong, (name, given.get("path"), said)
    return said


def no(words, name, **given):
    wrong, said = call(name, **given)
    assert wrong and words in said, (name, given.get("path"), words, said)


def work():
    assert job["tools"] is True and job["module"] == job["by"] == "lighthouse" and job["archive_when_done"] is True, "the job"
    assert job["model"] == "opus" and 0 < len(job["title"]) <= 80 and "planner for" in job["title"], job["title"]
    assert "zebra" not in job["prompt"] and len(job["prompt"]) < 20000, "the brief is in the prompt"

    hello = rpc("initialize", {"protocolVersion": "2025-06-18"})["result"]
    assert hello["protocolVersion"] == "2025-06-18" and "ticket" in hello["instructions"] and "tools" in hello["capabilities"], hello
    assert rpc("ping")["result"] == {} and rpc("nonsense")["error"]["code"] == -32601
    note = urllib.request.Request("http://desk:8081/mcp", b'{"jsonrpc": "2.0", "method": "notifications/initialized"}')
    with urllib.request.urlopen(note, timeout=10) as r:
        assert r.status == 202 and r.read() == b""
    tools = rpc("tools/list")["result"]["tools"]
    assert [t["name"] for t in tools] == ["files", "read", "write", "edit", "remove", "build", "finish"], tools
    assert all(t["inputSchema"]["required"][0] == "ticket" and len(t["description"]) < 100 for t in tools), tools

    # what is there, and what the keeper put beside it
    listed = yes("files")
    assert MAIN in listed and "BRIEF.md" in listed and "reference/link.lua" in listed and ".git/" not in listed, listed
    assert "zebra" in yes("read", path="BRIEF.md") and "class MainActivity" in yes("read", path=MAIN)
    assert "LINK OK" in yes("read", path="reference/link.lua")

    # every way out
    for path in ("../x", "/etc/passwd", "src/../../x", "./x", "src//x", "", ".", "..", "src/..", ".git/config", "src/.git/x", ".GIT/x", "x\n", "x\0", "a/" * 101 + "x"):
        no("A path is relative", "write", path=path, text="x")
        no("A path is relative", "read", path=path)
        no("A path is relative", "remove", path=path)
        no("A path is relative", "edit", path=path, old="x", new="y")
    for name, more in (("write", {"text": "x"}), ("edit", {"old": "a", "new": "b"}), ("remove", {})):
        no("read-only", name, path="reference/link.lua", **more)
        no("belongs to the Lighthouse", name, path="assets/lighthouse.txt", **more)
    no("12 parts", "write", path="a/" * 12 + "x", text="x")
    no("There is no file", "read", path="reference/BRIEF.md")
    no("There is no file", "read", path="src")
    no("did not work", "write", path="src", text="x")
    no("did not work", "write", path="BRIEF.md/x", text="x")
    no("1 MB", "write", path="assets/big.txt", text="x" * (2**20 + 1))
    no("takes these", "write", path="x")
    no("takes these", "read", path=5)
    no("no such tool", "shell", command="id")
    no("This run is over.", "files", key="nope")
    no("This run is over.", "write", key="", path="x", text="x")

    # a long file is cut, and one that is not text is not read
    yes("write", path="assets/long.txt", text="é" * 150_000)
    said = yes("read", path="assets/long.txt")
    assert said.startswith("é" * 100_000) and said.endswith("[Cut here: the first 200000 of 300000 bytes.]"), said[-80:]
    yes("write", path="assets/binary", text="a\0b")
    no("not a text file", "read", path="assets/binary")
    yes("remove", path="assets/long.txt")
    yes("remove", path="assets/binary")
    yes("write", path="notes/deep/old.txt", text="old")
    yes("remove", path="notes/deep/old.txt")
    no("There is no file", "remove", path="notes/deep/old.txt")
    assert "notes" not in yes("files")

    # a change that does not compile, and then does
    yes("write", path=PLAN, text=JAVA)
    said = yes("build")
    assert "It does not compile" in said and re.search(r"^src/app/hello/Plan\.java:4: error: ';' expected$", said, re.M), said
    no("occurs 0 times", "edit", path=PLAN, old="walrus", new="")

    no("exactly once", "edit", path=PLAN, old="", new="x")
    yes("edit", path=PLAN, old='"zebra"', new='"zebra";')
    yes("edit", path=MAIN, old="// more", new="// The plan is in Plan.java.")
    said = yes("build")
    assert said.startswith("ok") and "Built app.hello version 1" in said, said

    no("2000 characters", "finish", summary="x" * 2001)
    no("some words", "finish", summary=" \n")
    yes("finish", summary="A zebra planner\n\nNew: \x1b[31mthe plan. Try it first.")
    over()


def over():
    for name, more in (("files", {}), ("read", {"path": "BRIEF.md"}), ("write", {"path": "x", "text": "x"}), ("build", {}), ("finish", {"summary": "x"})):
        no("This run is over.", name, **more)


def begin():
    yes("write", path="half.txt", text="half\n")


def go_on():
    assert yes("read", path="half.txt") == "half\n"


def crowd():
    """Many send junk that is large once it is read; the desk still answers."""

    def junk(body):
        with contextlib.suppress(OSError):  # some are turned away
            urllib.request.urlopen(urllib.request.Request("http://desk:8081/mcp", body), timeout=100)

    large, deep = b"[" + b"{}," * (2**20 - 1) + b"{}]", b"[" * 2**20
    crowd = [threading.Thread(target=junk, args=(body,)) for body in [large] * 12 + [deep]]
    for t in crowd:
        t.start()
    for t in crowd:
        t.join()
    assert rpc("ping")["result"] == {}


def quick():
    start = time.monotonic()
    assert rpc("ping")["result"] == {} and time.monotonic() - start < 3, "the port is slow to answer"


def drips():
    """Slow senders: a body holds nobody else up, and headers have 10 seconds."""
    head = b"POST /mcp HTTP/1.1\r\nHost: x\r\nContent-Length: 1000\r\n"
    slow = [socket.create_connection(("desk", 8081)) for _ in range(12)]
    for s in slow:
        s.sendall(head + b"\r\n{")
    idle, drip = (socket.create_connection(("desk", 8081)) for _ in range(2))
    drip.sendall(head + b"X: ")
    start, closed = time.monotonic(), {}
    while len(closed) < 2 and time.monotonic() - start < 15:
        with contextlib.suppress(OSError):
            drip.sendall(b"x")
        for s in slow:
            with contextlib.suppress(OSError):
                s.sendall(b" ")
        quick()
        for s in {idle, drip} - set(closed):
            s.settimeout(0.5)
            try:
                s.recv(1)
            except socket.timeout:
                continue
            except OSError:
                pass
            closed[s] = time.monotonic() - start
    assert len(closed) == 2 and all(8 < after < 14 for after in closed.values()), closed.values()


def stranger():
    assert "walrus" in yes("read", path="BRIEF.md")
    listed = yes("files")
    assert "reference/" not in listed and MAIN not in listed, listed
    no("There is no file", "read", path="reference/link.lua")
    no("2000 files and folders", "write", path="a/" * 11 + "x", text="x")
    yes("write", path="src/Y.java", text="x")


def spent():
    no("Only finish works now", "files")
    for _ in range(4):
        no("some words", "finish", summary="")
    yes("finish", summary="Out of calls")


def finish():
    yes("finish", summary="A second round")


globals()[sys.argv[1]]()
