"""python3 server/test_server.py: central and a satellite on loopback, driven as a visitor, a game, a page and a keeper."""

from __future__ import annotations

import base64
import contextlib
import gzip
import hashlib
import io
import json
import os
import re
import select
import socket
import sqlite3
import stat
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import tomllib
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import server as S


def ask(base: str, method: str, path: str, body: object = None, token: str = "", headers: dict | None = None):
    """Status, headers and bytes."""
    h = dict(headers or {})
    if token:
        h["Authorization"] = f"Bearer {token}"
    data = None
    if body is not None:
        data, h["Content-Type"] = (body if isinstance(body, bytes) else json.dumps(body).encode()), "application/json"
    try:
        with urllib.request.urlopen(urllib.request.Request(base + path, data, h, method=method), timeout=10) as r:
            return r.status, r.headers, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.headers, e.read()


def call(base: str, method: str, path: str, body: object = None, token: str = "", headers: dict | None = None):
    status, got, raw = ask(base, method, path, body, token, headers)
    return status, json.loads(raw) if got["Content-Type"] == "application/json" else raw


def start(app: S.App):
    server = S.serve(app, "127.0.0.1", 0)
    threading.Thread(target=server.serve_forever, args=(0.02,), daemon=True).start()
    return server, "http://127.0.0.1:%s" % server.server_address[1]


@contextlib.contextmanager
def limits(**new: float):
    """The server with other limits for a while."""
    old = {k: getattr(S, k) for k in new}
    vars(S).update(new)
    try:
        yield
    finally:
        vars(S).update(old)


def key_line(kind: str = "ssh-ed25519") -> str:
    blob = len(kind).to_bytes(4, "big") + kind.encode() + (32).to_bytes(4, "big") + bytes(range(32))
    return f"{kind} {base64.b64encode(blob).decode()}"


def notes(deck: bytes) -> int:
    with tempfile.NamedTemporaryFile() as f:
        f.write(zipfile.ZipFile(io.BytesIO(deck)).read("collection.anki2"))
        f.flush()
        return sqlite3.connect(f.name).execute("select count(*) from notes").fetchone()[0]


def mode(f: Path) -> int:
    return stat.S_IMODE(f.stat().st_mode)


def units(app: S.App) -> None:
    assert [S.level(x) for x in (0, 59, 60, 179, 180, 359, 360)] == [1, 1, 2, 2, 3, 3, 4]
    done, pet = list(app.known["done"])[:2], next(iter(app.known["pets"]))
    got = S.clean({"name": "A" * 99 + "\n", "xp": 1e99, "done": {done[0]: 9, done[1]: "x", "no.such": 3}, "gems": {}, "pets": [pet, 3, pet, "no"],
                   "pet": "no", "streak": float("nan"), "best": True, "keys": -4, "room": ["x"]}, app.known)
    assert got["name"] == "A" * 24 and got["xp"] == 1200 and got["done"] == {done[0]: 3, done[1]: 0}, got
    assert got["gems"] == [] and got["pets"] == [pet] and got["streak"] == got["best"] == got["keys"] == 0 and got["pet"] == got["room"] == ""
    for name, seen in {"Zoë K.": "Zoë K.", "明日香": "明日香", " \u202eevil\u202c ": "evil", "<b>x</b>": "bxb", "a" * 30: "a" * 14, "e" + "\u0301" * 9: "é\u0301\u0301",
                       "": "Someone", "...": "Someone", "\u3164": "Someone", "🙂": "Someone", S.RUDE[0].upper(): "Someone", ".".join(S.RUDE[1]): "Someone"}.items():
        assert S.nice(name) == seen, (name, S.nice(name))
    assert S.unix("Robin", set(), "ABC234") == "robin"
    assert S.unix("Zoë  K.", {"zoek"}, "ABC234") == "zoek2"
    for odd in ("", "root", "42", "❤"):
        assert S.unix(odd, set(), "ABC234") == "pabc234", odd
    assert S.public_key(key_line() + " me@my mac\n") == key_line()
    for bad in ("", 7, "-----BEGIN OPENSSH PRIVATE KEY-----", key_line() + "\nssh-rsa AAAA", key_line("ssh-rsa").replace("ssh-rsa ", "ssh-ed25519 "),
                "ssh-ed25519 " + "A" * 60, "command=\"x\" " + key_line()):
        try:
            S.public_key(bad)
        except S.Bad as e:
            assert e.status == 400
        else:
            raise AssertionError(bad)


def pages(base: str, app: S.App) -> None:
    """What anyone on the internet gets."""
    assert call(base, "GET", "/healthz") == (200, b"ok")
    for path in ("/", "/me", "/play", "/admin"):
        status, headers, html = ask(base, "GET", path)
        assert status == 200 and html.startswith(b"<!doctype html>") and b"@URL@" not in html and b"<!--base-->" not in html, path
        rules = headers["Content-Security-Policy"]
        allowed = next(r for r in rules.split("; ") if r.startswith("script-src"))
        scripts = re.findall(r"<script[^>]*>(.*?)</script>", html.decode(), re.S)
        assert len(scripts) == 2 and "unsafe" not in allowed, path
        for x in scripts:  # what the browser is told to run is what is there, with this server's address filled in
            assert base64.b64encode(hashlib.sha256(x.encode()).digest()).decode() in allowed, path
        assert not re.search(rb"\son\w+=", html), path  # the rules would not let it run
        status, headers, small = ask(base, "GET", path, headers={"Accept-Encoding": "gzip"})
        assert headers["Content-Encoding"] == "gzip" and gzip.decompress(small) == html
        assert ask(base, "HEAD", path)[2] == b""
    assert ask(base, "GET", "/api/v1/board", headers={"Accept-Encoding": "gzip"})[1]["Content-Encoding"] is None

    html = ask(base, "GET", "/")[2].decode()
    content = app.content
    far = {z["id"] for z in content["zones"] if z.get("optional")}
    for n, z in enumerate(content["zones"], 1):
        assert f'<span class="n">{"≈" if z.get("island") else f"{n:02}"}</span><div><b>{z["name"]}</b>' in html, z["name"]
    assert f"{sum(len(z['challenges']) for z in content['zones'])} challenges<" in html
    for many, what in ((sum(p.get("zone") not in far for p in content["pets"]), "of them hide"), (sum(g["zone"] not in far for g in content["gems"]), "gems, each")):
        assert f"<p>{many} {what}" in html, (many, what)
    for path in re.findall(r'(?:href|src|srcset)="((?:site|i)\b[^"]*)"', html) + ["site/share.png"]:
        status, headers, data = ask(base, "GET", "/" + path)
        assert status == 200 and data and headers["Content-Type"].startswith("image/" if path != "i" else "text/plain"), path
    for path in ("/site/", "/site/../server.py", "/server.py", "/me/x", "/api", "/api/v1", "/index.html"):
        assert ask(base, "GET", path)[0] in (401, 404), path

    # the installer and the game, for anyone, with nobody's key in them
    status, script = call(base, "GET", "/i")
    assert status == 200 and f'URL="{base}"'.encode() in script and b"@URL@" not in script
    assert call(base, "GET", "/i", headers={"Host": 'x";rm -rf /;"'})[0] == 400
    with tempfile.NamedTemporaryFile(suffix=".sh") as f:
        f.write(script)
        f.flush()
        subprocess.run(["sh", "-n", f.name], check=True)
    status, tar = call(base, "GET", "/dl/vimsy.tar.gz")
    with tarfile.open(fileobj=io.BytesIO(tar)) as t:
        names = t.getnames()
        assert {"init.lua", "bin/vimsy", "runner.py", "apkg.py", "VERSION", "LICENSE", "BUILD", "lua/vimsy/init.lua"} <= set(names), names
        assert not [n for n in names if n.startswith(("server", "tests", "box", ".")) or "__pycache__" in n], names
        assert t.getmember("bin/vimsy").mode == 0o755
        assert t.extractfile("BUILD").read().decode().strip() == app.build
    assert call(base, "GET", "/api/v1/version") == (200, {"latest": app.build})


def hidden(server) -> None:
    """A request hidden in the body of another is never answered: whoever stands in front, like LifeOS's edge, did not see it."""
    inner = b"GET /healthz HTTP/1.1\r\nHost: x\r\n\r\n"
    size, chunks = b"Content-Length: %d\r\n", b"Transfer-Encoding: chunked\r\n"
    whole = b"%x\r\n%s\r\n0\r\n\r\n" % (len(inner), inner)
    for head, body in (
        (b"GET / HTTP/1.1\r\n" + size % len(inner), inner), (b"GET /none HTTP/1.1\r\n" + chunks, whole), (b"HEAD / HTTP/1.1\r\n" + size % len(inner), inner),
        (b"POST /none HTTP/1.1\r\n" + size % (S.BODY + 1), inner), (b"POST /none HTTP/1.1\r\nContent-Length: -1\r\n", inner),
        (b"POST /none HTTP/1.1\r\nContent-Length: +3\r\n", b"{} " + inner), (b"POST /none HTTP/1.1\r\nTransfer-Encoding: gzip\r\n", inner),
        (b"POST /none HTTP/1.1\r\n" + chunks, b"-1\r\n" + inner), (b"POST /none HTTP/1.1\r\n" + chunks, b"nope\r\n" + inner),
        (b"POST /none HTTP/1.1\r\nConnection: close\r\n" + size % 2, b"[]" + inner),
    ):  # fmt: skip
        with socket.create_connection(server.server_address, timeout=5) as s:
            s.sendall(head + b"Host: x\r\n\r\n" + body)
            assert s.makefile("rb").read().count(b"HTTP/1.1 ") == 1, (head, body)  # and hung up, or this would wait
    with socket.create_connection(server.server_address, timeout=5) as s:  # while one read to its end leaves the line open
        s.sendall(b"POST /none HTTP/1.1\r\nHost: x\r\n%s\r\n[]" % (size % 2) + b"GET /healthz HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n")
        assert s.makefile("rb").read().count(b"HTTP/1.1 ") == 2


def greedy(server, base: str) -> None:
    """Callers after memory or a place, not an answer: they get little of either."""
    line = lambda: socket.create_connection(server.server_address, timeout=5)
    status = lambda s: s.makefile("rb").readline().split()[1]
    with line() as s:
        s.sendall(b"GET / HTTP/1.1\r\n" + b"X: %s\r\n" % (b"x" * 1000) * (S.HEAD // 1005 + 1))
        assert status(s) == b"431"
    with limits(SLOW=0.2), line() as s:
        s.sendall(b"POST / HTTP/1.1\r\nContent-Length: 99\r\n\r\n")
        for _ in range(4):
            s.sendall(b"{")
            if select.select([s], [], [], 0.1)[0]:  # answered: more would break the pipe
                break
        assert status(s) == b"408"
    deep = lambda n: b'{"a": ["]]", "\\"]", ' + b"[" * n + b"]" * n + b"]}"
    assert call(base, "POST", "/none", deep(S.DEEP - 2))[0] == 404  # read, and there is nothing at that address
    for body in (deep(S.DEEP - 1), deep(30000), b"[" * S.BODY, deep(30000).decode().encode("utf-16")[: S.BODY]):
        assert call(base, "POST", "/none", body)[0] == 400

    while any("process_request" in t.name for t in threading.enumerate()):  # who was served has gone
        time.sleep(0.01)
    with limits(CALLERS=threading.active_count() + 2):
        waiting = [line() for _ in range(3)]
        with line() as s:
            assert s.recv(1) == b""  # hung up on
        waiting.pop().close()
        for _ in range(100):
            with contextlib.suppress(OSError):
                assert call(base, "GET", "/healthz") == (200, b"ok")
                break
            time.sleep(0.05)
        else:
            raise AssertionError("a place given back is not given again")
        for s in waiting:
            s.close()


def central(state: Path) -> None:
    app = S.App(state)
    server, base = start(app)
    units(app)
    pages(base, app)
    hidden(server)
    greedy(server, base)
    content, owner = app.content, app.owner
    post = lambda path, body, token="": call(base, "POST", path, body, token)
    boss = lambda path, body: call(base, "POST", "/admin/api" + path, body, app.key)
    names = lambda token="": [r["name"] for r in call(base, "GET", "/api/v1/board", token=token)[1]["rows"]]

    # nobody is the keeper by saying so, and the keeper's key is no player's
    for headers in ({}, {"X-LifeOS-User": "owner"}, {"Host": S.ADMIN + ".example", "X-LifeOS-User": "owner"}):
        assert call(base, "GET", "/api/view", headers=headers)[0] == call(base, "GET", "/api/deck", headers=headers)[0] == 401
        for method, path in (("GET", ""), ("POST", ""), ("POST", "/players"), ("POST", f"/players/{owner['id']}"), ("POST", "/remove")):
            body = {"name": "Mallory", "joining": False, "lighthouse": True, "ids": []} if method == "POST" else None
            for token in ("", "nope", owner["token"]):
                assert call(base, method, "/admin/api" + path, body, token, headers)[0] == 401, path
    assert call(base, "GET", "/api/v1/view", token=app.key)[0] == 401 and len(app.players) == 1
    everyone = lambda: {p["id"]: p for p in call(base, "GET", "/admin/api", token=app.key)[1]["players"]}
    assert call(base, "GET", "/admin/api/course")[0] == 401
    course = call(base, "GET", "/admin/api/course", token=app.key)[1]["zones"]
    assert [z["id"] for z in course] == [z["id"] for z in content["zones"]] and all(z["about"] and z["gems"] and z["challenges"] for z in course)
    assert course[0]["about"] == "Moving with h j k l" and [k["key"] for k in course[0]["keys"]][:4] == list("hjkl")
    assert [(p["owner"], p["public"], p["lighthouse"], p["seen"]) for p in everyone().values()] == [(True, True, True, 0)]
    assert names() == []  # who has not played is on no scoreboard

    # someone plays without a word to this server, then joins the scoreboard from the game
    status, visitor = post("/api/v1/join", {"public": True})
    assert status == 200 and set(visitor) == {"id", "token"}
    zone, gems, pet = content["zones"][0], [g["id"] for g in content["gems"][:2]], content["pets"][0]["id"]
    told = {"v": app.build, "name": "Vera", "xp": 200, "done": {zone["challenges"][0]["id"]: 3, zone["challenges"][1]["id"]: 2},
            "gems": gems, "pets": [pet], "badges": {}, "pet": pet, "streak": 2, "best": 4, "room": zone["id"] + ".beach"}
    assert post("/api/v1/sync", told)[0] == 401
    assert post("/api/v1/sync", told, visitor["token"]) == (200, {"latest": app.build, "approved": True, "public": True})
    assert call(base, "GET", "/api/v1/board") == (200, {"rows": [
        {"name": "Vera", "level": 3, "title": content["titles"][2], "xp": 200, "stars": 5, "n": 1, "me": False, "public": True}]})
    assert call(base, "GET", "/api/v1/board", token="nope")[0] == 401

    # that brings no way to the Lighthouse, whatever is asked
    assert post("/api/v1/key", {"key": key_line()}, visitor["token"])[0] == 403
    post("/api/v1/sync", {**told, "lighthouse": True, "invited": True, "owner": True}, visitor["token"])
    assert post("/api/v1/join", {"public": "yes", "lighthouse": True, "invited": True})[0] == 200
    free = [p for p in app.players.values() if p is not owner]
    assert len(free) == 2 and not any(p["lighthouse"] or p["invited"] or p.get("owner") or p.get("user") for p in free) and not free[1]["public"]
    assert call(base, "GET", "/api/v1/me", token=visitor["token"]) == (200, {"id": visitor["id"], "user": None, "key": None, "lighthouse": False})

    # the keeper adds two friends, one of them for the Lighthouse too
    assert boss("/players", {"name": " "})[0] == 400
    ids = [boss("/players", {"name": n, "lighthouse": on})[1]["id"] for n, on in (("Ada", True), ("Ben", "yes"))]
    ada, ben = (everyone()[i] for i in ids)
    assert (ada["label"], ada["invited"], ada["lighthouse"], ada["public"]) == ("Ada", True, True, False) and not ben["lighthouse"]
    assert ada["install"].startswith(f"curl -fsSL {base}/i | sh -s -- ") and "install" not in everyone()[visitor["id"]]
    ada, ben = (p["install"].split()[-1] for p in (ada, ben))
    assert post("/api/v1/sync", {**told, "name": "Ada L", "xp": 240}, ada)[0] == 200
    assert post("/api/v1/sync", {"name": "Ben", "xp": 90}, ben)[0] == 200
    assert post("/api/v1/sync", {"name": "Kay", "xp": 900}, owner["token"])[0] == 200
    # friends see one another, the world only who is on the public scoreboard, and nobody a name the keeper gave
    assert names() == names(visitor["token"]) == ["Kay", "Vera"] and names(ada) == names(ben) == ["Kay", "Ada L", "Vera", "Ben"]
    assert [(r["n"], r["me"], r["public"]) for r in call(base, "GET", "/api/v1/board", token=ada)[1]["rows"]] == [
        (1, False, True), (2, True, False), (3, False, True), (4, False, False)]
    app.players[ids[0]]["label"] = "Secret"
    for path in ("/api/v1/board", "/api/v1/view"):
        for token in (ada, ben, visitor["token"]):
            assert b"Secret" not in ask(base, "GET", path, token=token)[2]
    post("/api/v1/sync", {**told, "name": S.RUDE[0]}, visitor["token"])
    assert names() == ["Kay", "Someone"] and everyone()[visitor["id"]]["name"] == S.RUDE[0]  # the keeper sees what it was

    # one's own page and flashcards
    view = call(base, "GET", "/api/v1/view", token=ada)[1]
    open_gems = [g for g in content["gems"] if g["zone"] != "lighthouse"]  # no Lighthouse here, so none of its zone
    assert view["me"]["played"] and (view["me"]["lo"], view["me"]["hi"], view["me"]["streak"]) == (180, 360, 2)
    assert view["me"]["install"] == f"curl -fsSL {base}/i | sh -s -- {ada}" and view["me"]["approved"]
    assert [z["id"] for z in view["zones"]] == [z["id"] for z in content["zones"] if not z.get("optional")]
    assert [g["id"] for g in view["gems"]] == gems and view["gems_total"] == len(open_gems) < len(content["gems"])
    assert view["zones"][0]["cells"] == [3, 2] + [0] * (len(zone["challenges"]) - 2) and view["here"] == zone["id"]
    pets = view["pets"]
    assert pets[0]["have"] and pets[0]["fact"] and not pets[1]["have"] and "fact" not in pets[1] and "name" not in pets[1]
    status, deck = call(base, "GET", "/api/v1/deck", token=ada)
    assert status == 200 and notes(deck) == 2  # only what she has earned
    assert notes(call(base, "GET", "/api/v1/deck", token=owner["token"])[1]) == 0

    # an ssh key, for who may go to the Lighthouse, and one login name each
    assert post("/api/v1/key", {"key": key_line()}, ben)[0] == 403
    assert post("/api/v1/key", {"key": "ssh-ed25519 nope"}, ada)[0] == 400
    assert post("/api/v1/key", {"key": key_line() + " ada@mac"}, ada) == (200, {"ok": True, "ssh": None})
    assert call(base, "GET", "/api/v1/me", token=ada)[1] == {"id": ids[0], "user": "adal", "key": key_line(), "lighthouse": True}
    post("/api/v1/sync", {"name": "ada l", "xp": 1}, visitor["token"])
    assert boss(f"/players/{visitor['id']}", {"lighthouse": True}) == (200, {"ok": True})
    assert everyone()[visitor["id"]]["invited"] and app.players[visitor["id"]]["user"] == "adal2"
    assert boss(f"/players/{visitor['id']}", {"lighthouse": False})[0] == 200
    assert call(base, "GET", "/api/v1/me", token=visitor["token"])[1]["lighthouse"] is False

    # a body in chunks, as Caddy sends HTTP/2's, and one too big
    raw = json.dumps({"name": "Ada L", "xp": 250}).encode()
    with socket.create_connection(server.server_address) as s:
        s.sendall(b"POST /api/v1/sync HTTP/1.1\r\nHost: x\r\nAuthorization: Bearer %s\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n" % ada.encode()
                  + b"%x\r\n%s\r\n%x\r\n%s\r\n0\r\n\r\n" % (5, raw[:5], len(raw) - 5, raw[5:]))
        assert s.makefile("rb").readline().split()[1] == b"200"
    assert app.players[ids[0]]["state"]["xp"] == 250
    assert post("/api/v1/sync", b"[1]", ada)[0] == 400
    assert post("/api/v1/sync", b"{" + b" " * S.BODY, ada)[0] == 413

    # leaving the scoreboard: a friend is only hidden, who came for it alone is forgotten
    assert post("/api/v1/public", {"on": 1}, ada)[0] == 400 and post("/api/v1/public", {"on": True})[0] == 401
    assert post("/api/v1/public", {"on": True}, ada) == (200, {"ok": True}) and "Ada L" in names()
    assert post("/api/v1/public", {"on": False}, ada) == (200, {"ok": True}) and "Ada L" not in names()
    status, seat = post("/api/v1/join", {"label": "vimsy.guest.example"})
    assert post("/api/v1/public", {"on": False}, seat["token"]) == (200, {"ok": True}) and seat["id"] in app.players
    brief = post("/api/v1/join", {"public": True})[1]
    assert (state / "players" / f"{brief['id']}.json").exists()
    assert post("/api/v1/public", {"on": False}, brief["token"]) == (200, {"ok": True, "gone": True})
    assert brief["id"] not in app.players and not (state / "players" / f"{brief['id']}.json").exists()
    assert call(base, "GET", "/api/v1/view", token=brief["token"])[0] == 401

    # the keeper removes: one, or many who came by themselves
    assert boss(f"/players/{owner['id']}", {"remove": True})[0] == 400 and boss("/players/NOBODY", {"remove": True})[0] == 404
    assert boss(f"/players/{ids[1]}", {})[0] == 400 and boss(f"/players/{ids[1]}", {"public": "no"})[0] == 400
    assert boss(f"/players/{ids[1]}", {"remove": True}) == (200, {"ok": True}) and post("/api/v1/sync", {}, ben)[0] == 401
    assert boss("/remove", {"ids": [seat["id"], ids[0], owner["id"], 7, "NOBODY"]})[0] == 200
    assert seat["id"] not in app.players and {ids[0], owner["id"]} <= app.players.keys()

    # the door shuts when the keeper says so, and cannot be used to fill the disk
    assert boss("", {"joining": False})[0] == 200 and post("/api/v1/join", {})[0] == 403
    assert boss("", {"joining": True})[0] == 200 and boss("", {"joining": 1})[0] == 404
    app.joins.clear()
    with limits(JOINS=9):
        for i in range(S.JOINS):
            assert post("/api/v1/join", {"label": f"{i:03}" * 99})[0] == 200
        assert post("/api/v1/join", {})[0] == 429
    free = [p for p in app.players.values() if not p["invited"]]
    assert max(len(p["label"]) for p in free) == 80
    away, idle = free[:2]
    post("/api/v1/sync", {"name": "Away", "xp": 10}, away["token"])
    with limits(PLAYERS=len(free)):  # full: who came and never played makes room after an hour, a player after 90 days
        assert post("/api/v1/join", {})[0] == 429
        idle["created"] -= 3601
        assert post("/api/v1/join", {})[0] == 200 and idle["id"] not in app.players
        away["created"] -= 10**7
        away["seen"] -= 89 * 86400
        assert post("/api/v1/join", {})[0] == 429
        away["seen"] -= 86401
        assert post("/api/v1/join", {})[0] == 200 and away["id"] not in app.players
    assert sum(not p["invited"] for p in app.players.values()) == len(free)

    server.shutdown()
    files = list((state / "players").iterdir())
    assert {mode(f) for f in [*files, state / "admin.key"]} == {0o600} and {f.stem for f in files} == app.players.keys()
    (state / "players" / "BROKEN.json").write_text("{")
    again = S.App(state)  # a restart keeps everyone and makes no second keeper
    assert again.players == app.players and again.key == app.key and again.owner["id"] == owner["id"]

    lighthouse = S.App(state, box="https://lighthouse.example")
    her, way = lighthouse.players[ids[0]], {"user": "adal", "url": "https://lighthouse.example"}
    assert lighthouse.sync(her, {"name": "Ada L"})["ssh"] == way == lighthouse.ssh(her)
    assert "ssh" not in lighthouse.sync(lighthouse.players[visitor["id"]], {"name": "Vera"})  # let in no more, though the login name stays
    assert "ssh" not in lighthouse.sync(lighthouse.add("", lighthouse=True), {})  # no name yet, so no login
    rows = {p["id"]: p for p in lighthouse.everyone("http://x")["players"]}
    assert rows[ids[0]]["link"] == f"vimsy lighthouse http://x {ada}" and "link" not in rows[visitor["id"]]

    # What needs a Lighthouse shows only to who may go there; a pet of a zone the game does not have, to nobody.
    far = {"zones": [{"id": "far", "name": "Far", "optional": True, "challenges": []}], "badges": [{"id": "farb", "zone": "far", "name": "", "desc": ""}],
           "pets": [{"id": p, "zone": z, "art": [], "how": "", "name": "", "fact": ""} for p, z in (("gull", "far"), ("lost", "nowhere"))]}
    for a in (again, lighthouse):
        a.content = {**a.content, **{k: a.content[k] + v for k, v in far.items()}}
    ids_of = lambda a, pid: {x["id"] for k in ("zones", "pets", "badges") for x in a.view(a.players[pid], "")[k]} & {"far", "gull", "farb", "lost"}
    assert ids_of(again, ids[0]) == ids_of(lighthouse, visitor["id"]) == set() and ids_of(lighthouse, ids[0]) == {"far", "gull", "farb"}


def edge(state: Path) -> None:
    """Under a LifeOS: its login is the keeper's, on an address of its own. Here loopback stands for its edge."""
    app = S.App(state / "a", own="https://vimsy.example", edge="localhost")
    server, base = start(app)
    assert app.key == "" and not (state / "a" / "admin.key").exists()
    host, user = {"Host": S.ADMIN + ".example"}, {"X-LifeOS-User": "owner"}
    assert call(base, "GET", "/api/view", headers=user)[1]["me"]["install"].startswith("curl -fsSL https://vimsy.example/i | sh -s -- ")
    assert call(base, "GET", "/api/view")[0] == 401
    tries = [("GET", "/admin"), ("GET", "/admin/api"), ("POST", "/admin/api/players"), ("POST", f"/admin/api/players/{app.owner['id']}"), ("POST", "/admin/api/remove")]
    for method, path in tries:
        for headers in ({}, host, user, {**user, "Host": "vimsy.example"}, {**user, "Host": "x.vimsy-admin.example"}):
            assert call(base, method, path, {"name": "M"} if method == "POST" else None, headers=headers)[0] == 404, (path, headers)
    assert call(base, "GET", "/admin", headers={**host, **user})[1].startswith(b"<!doctype html>")
    assert call(base, "POST", "/admin/api/players", {"name": "Ada"}, headers={**host, **user})[0] == 200
    got = call(base, "GET", "/admin/api", headers={**host, **user})[1]
    assert got["url"] == "https://vimsy.example" and [p["label"] for p in got["players"]] == ["", "Ada"]
    server.shutdown()

    elsewhere = S.App(state / "b", edge="no-such-host.invalid")  # who asks is not the edge, whatever they say
    server, base = start(elsewhere)
    assert call(base, "GET", "/api/view", headers=user)[0] == 401
    assert call(base, "GET", "/admin/api", headers={**host, **user})[0] == call(base, "GET", "/admin/api", headers={**host, "Authorization": "Bearer "})[0] == 404
    server.shutdown()


def before(state: Path) -> None:
    """The one file that held everybody until 0.4."""
    state.mkdir()
    old = {i: {"id": i, "token": i * 4, "label": label, "approved": ok, "created": 5, "state": st, **more} for i, label, ok, st, more in (
        ("OWNER2", "", True, {"name": "kay", "xp": 70, "done": {}, "gems": [], "pets": [], "badges": []}, {"owner": True, "user": "kay", "seen": 9}),
        ("FRIEND", "vimsy.guest.example", True, None, {}),
        ("WAITER", "vimsy.other.example", False, None, {}))}
    (state / "players.json").write_text(json.dumps(old))
    (state / "players.new").mkdir()  # a first try that was cut short
    app = S.App(state)
    assert {p["id"]: (p["invited"], p["lighthouse"], p["public"]) for p in app.players.values()} == {
        "OWNER2": (True, True, True), "FRIEND": (True, True, False), "WAITER": (False, False, False)}
    assert app.owner["id"] == "OWNER2" and app.owner["user"] == "kay" and app.by_token("FRIEND" * 4) and not any("approved" in p for p in app.players.values())
    assert app.board(None)[0]["name"] == "kay" and json.loads((state / "players.json").read_text()) == old
    app.drop(app.players["FRIEND"])
    assert "FRIEND" not in S.App(state).players  # it is read once


def satellite(state: Path) -> None:
    home = S.App(state / "central", own="http://central.example")
    server, base = start(home)
    app = S.App(state / "guest", own="https://vimsy.guest.example", central=base, edge="localhost")
    assert app.satellite and not home.satellite
    guest_server, guest = start(app)

    assert call(guest, "GET", "/healthz") == (200, b"ok")
    assert call(guest, "GET", "/") == call(guest, "GET", "/play")  # sent on to the player's page
    assert not (state / "guest" / "seat.json").exists()
    assert [call(guest, "GET", path)[0] for path in ("/api/view", "/api/deck")] == [404, 404]  # they hold her key
    mine = lambda path: call(guest, "GET", path, headers={"X-LifeOS-User": "owner"})
    status, view = mine("/api/view")
    seat = json.loads((state / "guest" / "seat.json").read_text())
    assert status == 200 and not view["me"]["played"] and view["me"]["install"] == f"curl -fsSL http://central.example/i | sh -s -- {seat['token']}", view
    assert mine("/api/view")[1] == view and len(home.players) == 2  # asked once, not at every look
    her = home.players[seat["id"]]
    assert (her["label"], her["invited"], her["lighthouse"], her["public"]) == ("vimsy.guest.example", False, False, False)
    for method, path in (("GET", "/admin"), ("GET", "/me"), ("GET", "/admin/api"), ("POST", "/admin/api/players"), ("GET", "/api/v1/view"), ("GET", "/i"),
                         ("GET", "/dl/vimsy.tar.gz"), ("POST", "/api/v1/join"), ("GET", "/api/v1/board"), ("GET", "/site/world.png")):
        assert call(guest, method, path, {} if method == "POST" else None, token=home.key)[0] == 404, path

    gem = home.content["gems"][0]["id"]
    assert call(base, "POST", "/api/v1/sync", {"name": "Grace", "xp": 70, "gems": [gem]}, token=seat["token"])[0] == 200
    view = mine("/api/view")[1]
    assert (view["me"]["name"], view["me"]["level"], [g["id"] for g in view["gems"]]) == ("Grace", 2, [gem])
    assert notes(mine("/api/deck")[1]) == 1

    # removed at central, the guest's page comes back as someone new, and no friend
    assert call(base, "POST", f"/admin/api/players/{seat['id']}", {"lighthouse": True}, token=home.key)[0] == 200
    assert call(base, "POST", f"/admin/api/players/{seat['id']}", {"remove": True}, token=home.key)[0] == 200
    view = mine("/api/view")[1]
    new = json.loads((state / "guest" / "seat.json").read_text())
    assert not view["me"]["played"] and new["id"] != seat["id"] and not home.players[new["id"]]["invited"]
    assert mode(state / "guest" / "seat.json") == 0o600

    server.shutdown()
    server.server_close()
    assert mine("/api/view") == mine("/api/deck") == (200, {"offline": True})
    guest_server.shutdown()


def manifests() -> None:
    """What LifeOS is told agrees with what is here."""
    game, keeper = S.ROOT / "lifeos.toml", S.ROOT / "admin/lifeos.toml"
    if game.exists():  # a satellite reaches only what the manifest names
        site = json.loads((S.HERE / "site.json").read_text())
        assert tomllib.loads(game.read_text())["net"]["egress"] == [site["central"].removeprefix("https://")]
    if keeper.exists():
        m = tomllib.loads(keeper.read_text())
        assert m["id"] == S.ADMIN and m["route"] == [{"path": "/admin", "auth": "session", "module": "vimsy"}]


if __name__ == "__main__":
    for name in ("VIMSY_URL", "VIMSY_BOX", "LIFEOS_URL", "LIFEOS_ID", "HTTPS_PROXY", "https_proxy", "HTTP_PROXY", "http_proxy"):
        os.environ.pop(name, None)
    with tempfile.TemporaryDirectory() as tmp:
        for test in (central, edge, before, satellite):
            test(Path(tmp) / test.__name__)
    manifests()
    print("ok server")
