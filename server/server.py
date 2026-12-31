"""Vimsy's server: the public site, the game download, players, scoreboard and pages. Standard library only.

Central keeps the players. A satellite (in a guest's LifeOS, where no address is public) shows one
player's page and passes its calls on to central.
"""

from __future__ import annotations

import base64
import codecs
import functools
import gzip
import hashlib
import hmac
import http.client
import io
import itertools
import json
import math
import mimetypes
import os
import re
import secrets
import shutil
import socket
import sys
import tarfile
import threading
import time
import unicodedata
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from types import SimpleNamespace
from urllib.parse import urlsplit

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT))
import apkg  # noqa: E402

GAME = (
    "bin", "init.lua", "lua", "modules", "samples", "runner.py", "shell", "VERSION", "LICENSE", "apkg.py", "tunnel.py", "lighthouse.py",
)  # fmt: skip
PLAYERS, JOINS = 5000, 1000  # at most: who joined by themselves, and joins an hour
TOP = 50  # rows of the scoreboard, and the reader's own
CALLERS = 100  # served at once
QUEUE = 64 * 1024  # bytes that wait in a socket for a slow reader: they count as the container's memory
HEAD, BODY, SLOW = 32 * 1024, 64 * 1024, 20  # of a request: bytes, bytes, and seconds the body may take
DEEP = 50  # levels of its JSON
ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
ADMIN = "vimsy-admin"  # the LifeOS module whose address the keeper's page has
DECK = ("application/octet-stream", {"Content-Disposition": 'attachment; filename="vimsy.apkg"'})
KEY = re.compile(r"(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(?:256|384|521)) ([A-Za-z0-9+/]{40,1100}={0,2})(?: [^\r\n]*)?")
HOST = re.compile(r"[A-Za-z0-9.-]{1,253}(:\d{1,5})?")
# names the Lighthouse's box has taken already
TAKEN = set(
    "root bin daemon adm lp sync shutdown halt mail news uucp operator man postmaster cron ftp sshd at squid "
    "xfs games cyrus vpopmail ntp smmsp guest nobody admin keeper vimsy lighthouse www".split()
)
# in no name on the scoreboard; only words no real name holds
RUDE = codecs.decode("shpx phag avttre avttn snttbg uvgyre cravf intvan juber ovgpu fyhg encvfg ergneq", "rot13").split()
LEET = str.maketrans("013457", "oieast")


class Bad(Exception):
    def __init__(self, status: int, error: str):
        self.status, self.error = status, error


def depth(text: str) -> int:
    """Of the brackets in JSON."""
    plain = "".join(re.sub(r"\\.", "", text, flags=re.S).split('"')[::2])  # what is not in a string
    return max(itertools.accumulate((c in "[{") - (c in "]}") for c in plain), default=0)


def level(xp: int) -> int:
    """As Sv.level in lua/vimsy/save.lua."""
    n = 1
    while xp >= 30 * n * (n + 1):
        n += 1
    return n


def text(v: object, n: int) -> str:
    return "".join(c for c in v if c.isprintable())[:n].strip() if isinstance(v, str) else ""


def num(v: object, top: int) -> int:
    ok = isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)
    return max(0, min(int(v), top)) if ok else 0


def nice(name: str) -> str:
    """A name as strangers see it: letters, marks and digits of any script, a little punctuation, nothing rude."""
    out, marks = "", 0
    for c in unicodedata.normalize("NFC", name):
        kind = unicodedata.category(c)[0]
        marks = marks + 1 if kind == "M" else 0
        if (kind in "LMN" or c in " -'._") and marks < 3 and c not in "\u115f\u1160\u3164\uffa0":  # those are blank
            out += c
    out = " ".join(out[:14].split())
    plain = unicodedata.normalize("NFKD", out).encode("ascii", "ignore").decode().lower().translate(LEET)
    rude = any(w in re.sub("[^a-z]", "", plain) for w in RUDE)
    return out if any(map(str.isalnum, out)) and not rude else "Someone"


def clean(b: dict, known: dict[str, dict[str, str]]) -> dict:
    """What a game says of itself, cut to what is kept: only ids the game has. An empty Lua table arrives as {}."""

    def ids(kind: str) -> list[str]:
        v = b.get(kind)
        return sorted({known[kind][x] for x in v if isinstance(x, str) and x in known[kind]}) if isinstance(v, list) else []

    said = b.get("done")
    done = {known["done"][k]: num(v, 3) for k, v in said.items() if k in known["done"]} if isinstance(said, dict) else {}
    return {
        "v": text(b.get("v"), 40),
        "name": text(b.get("name"), 24),
        "xp": min(num(b.get("xp"), 10**7), 1000 + 100 * len(done)),  # twice what the challenges give
        "done": done,
        "gems": ids("gems"),
        "pets": ids("pets"),
        "badges": ids("badges"),
        "pet": known["pets"].get(text(b.get("pet"), 64), ""),
        "streak": num(b.get("streak"), 10**5),
        "best": num(b.get("best"), 10**5),
        "keys": num(b.get("keys"), 10**10),
        "secs": num(b.get("secs"), 10**9),
        "room": text(b.get("room"), 64),
    }


def unix(name: str, taken: set[str], pid: str) -> str:
    """A login name for the Lighthouse from the name a player gave the game."""
    plain = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode().lower()
    base = re.sub(r"[^a-z0-9]", "", plain)[:16]
    if not base or not base[0].isalpha() or base in TAKEN:
        base = "p" + pid.lower()
    user, n = base, 2
    while user in taken:
        user, n = f"{base[:14]}{n}", n + 1
    return user


def public_key(raw: object) -> str:
    m = KEY.fullmatch(raw.strip()) if isinstance(raw, str) and len(raw) < 2000 else None
    if m:
        try:
            blob = base64.b64decode(m[2], validate=True)
        except ValueError:
            blob = b""
        if blob[4 : 4 + int.from_bytes(blob[:4], "big")] == m[1].encode():
            return f"{m[1]} {m[2]}"  # without its comment: this line lands in a file sshd reads
    raise Bad(400, "That is not a public key. It is the one line in the file ending .pub")


def pack() -> tuple[str, bytes]:
    """The game as a player downloads it, and this build's name: any change to the game gives a new one."""
    files = []
    for top in GAME:
        p = ROOT / top
        files += sorted(f for f in p.rglob("*") if f.is_file()) if p.is_dir() else [p] if p.is_file() else []
    files = [f for f in files if "__pycache__" not in f.parts]
    sha = hashlib.sha256()
    for f in files:
        sha.update(f.relative_to(ROOT).as_posix().encode() + b"\0" + f.read_bytes() + b"\0")
    build = f"{(ROOT / 'VERSION').read_text().strip()}+{sha.hexdigest()[:10]}"
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode="w:gz") as tar:
        for name, data, mode in [(f.relative_to(ROOT).as_posix(), f.read_bytes(), f.stat().st_mode) for f in files] + [
            ("BUILD", build.encode() + b"\n", 0)
        ]:
            info = tarfile.TarInfo(name)
            info.size, info.mtime, info.mode = len(data), int(time.time()), 0o755 if mode & 0o100 else 0o644
            tar.addfile(info, io.BytesIO(data))
    return build, out.getvalue()


def page(name: str, strict: bool) -> tuple[bytes, dict]:
    """A page with the style and script all pages share, and headers that let it run its own scripts alone.
    `strict` is for the pages LifeOS puts no script of its own in."""
    folder = HERE / "pages"
    shared = f"<style>\n{(folder / 'base.css').read_text()}</style>\n<script>\n{(folder / 'base.js').read_text()}</script>"
    html = (folder / f"{name}.html").read_text().replace("<!--base-->", shared)
    script, style = (
        " ".join(
            f"'sha256-{base64.b64encode(hashlib.sha256(x.encode()).digest()).decode()}'"
            for x in re.findall(rf"<{tag}>(.*?)</{tag}>", html, re.S)
        )
        for tag in ("script", "style")
    )
    rules = (
        f"default-src 'none'; script-src {script}; style-src {style}; style-src-attr 'unsafe-inline'; img-src 'self' data:; connect-src 'self'"
        if strict
        else f"script-src 'self' {script}; object-src 'none'"
    )
    return html.encode(), {"Content-Security-Policy": f"{rules}; base-uri 'none'; form-action 'none'", "Cache-Control": "no-cache"}


@functools.lru_cache(16)
def squeeze(body: bytes) -> bytes:
    return gzip.compress(body, 6, mtime=0)


def digest(token: str) -> bytes:
    return hashlib.sha256(token.encode()).digest()


def secret(path: Path, make) -> str:
    if not path.exists():
        with os.fdopen(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as f:
            f.write(make())
    return path.read_text().strip()


def save(path: Path, value: object) -> None:
    tmp = path.with_suffix(".tmp")
    with os.fdopen(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        json.dump(value, f)
    os.replace(tmp, path)


class App:
    def __init__(self, state: Path, own: str = "", central: str = "", box: str = "", edge: str = ""):
        self.own, self.central, self.box, self.edge = own.rstrip("/"), central.rstrip("/"), box.rstrip("/"), edge
        self.satellite = bool(self.central and self.own and self.own != self.central)
        self.state, self.lock, self.packing = state, threading.RLock(), threading.Lock()
        state.mkdir(parents=True, exist_ok=True)
        self.pages = {"/play": page("play", False)}
        if self.satellite:
            return
        self.pages |= {"/": page("index", True), "/me": page("play", True), "/admin": page("admin", False)}
        self.site = {f"/site/{f.name}": f.read_bytes() for f in (HERE / "site").iterdir()}
        self.content = json.loads((HERE / "content.json").read_text())
        self.known = {k: {x["id"]: x["id"] for x in self.content[k]} for k in ("gems", "pets", "badges")}
        self.known["done"] = {ch["id"]: ch["id"] for z in self.content["zones"] for ch in z["challenges"]}
        self.script = (HERE / "install.sh").read_text()
        self.build, self.tar = pack()
        self.key = "" if edge else secret(state / "admin.key", lambda: secrets.token_urlsafe(24))
        self.shut = state / "shut"  # this file is there while nobody new may join
        self.joins: list[float] = []
        self.players: dict[str, dict] = {}
        self.tokens: dict[bytes, dict] = {}
        self.load()

    def load(self) -> None:
        self.home = self.state / "players"
        if not self.home.exists():
            old, new = self.state / "players.json", self.state / "players.new"  # one file held them all before 0.4
            shutil.rmtree(new, ignore_errors=True)
            new.mkdir(mode=0o700)
            for p in json.loads(old.read_text()).values() if old.exists() else ():
                friend = p.pop("approved")
                save(new / f"{p['id']}.json", {**p, "invited": friend, "lighthouse": friend, "public": bool(p.get("owner"))})
            new.rename(self.home)
        for f in sorted(self.home.glob("*.json")):
            try:
                p = json.loads(f.read_text())
                p["state"] = p.get("state") and clean(p["state"], self.known)
                self.players[p["id"]] = self.tokens[digest(p["token"])] = p
            except (ValueError, KeyError, TypeError, AttributeError) as e:
                print(f"No player in {f}: {e!r}", file=sys.stderr, flush=True)
        if not any(p.get("owner") for p in self.players.values()):
            self.add("", owner=True, invited=True, lighthouse=True, public=True)
        self.owner = next(p for p in self.players.values() if p.get("owner"))

    @classmethod
    def from_env(cls) -> App:
        site, env = json.loads((HERE / "site.json").read_text()), os.environ
        lifeos = env.get("LIFEOS_URL", "")
        return cls(
            Path(env.get("VIMSY_STATE") or env.get("LIFEOS_STATE") or ROOT / "state"),
            own=env.get("VIMSY_URL") or lifeos,
            central=site["central"] if lifeos else "",
            box=env.get("VIMSY_BOX", site["lighthouse"] if lifeos else ""),
            edge=env.get("LIFEOS_EDGE", "lifeos-sys-caddy") if env.get("LIFEOS_ID") else "",
        )

    def from_edge(self, address: str) -> bool:
        """Only LifeOS's edge says who is signed in."""
        if not self.edge:
            return False
        try:
            return address in {a[4][0] for a in socket.getaddrinfo(self.edge, None)}
        except OSError:
            return False

    # ------------------------------------------------------------ central

    def put(self, p: dict) -> None:
        self.players[p["id"]] = self.tokens[digest(p["token"])] = p
        save(self.home / f"{p['id']}.json", p)

    def drop(self, p: dict) -> None:
        del self.players[p["id"]], self.tokens[digest(p["token"])]
        (self.home / f"{p['id']}.json").unlink(missing_ok=True)

    def by_token(self, token: str) -> dict | None:
        return self.tokens.get(digest(token))

    def add(self, label: str, **kw: bool) -> dict:
        """invited: the keeper let them in, and they see one another. lighthouse: they may go there.
        public: the whole world sees them on the scoreboard."""
        while (pid := "".join(secrets.choice(ALPHABET) for _ in range(6))) in self.players:
            pass
        p = {"id": pid, "token": secrets.token_urlsafe(24), "label": label, "created": int(time.time()), "state": None}
        self.put({**p, "invited": False, "lighthouse": False, "public": False, **kw})
        return self.players[pid]

    def join(self, label: object, public: bool) -> dict:
        """Anyone may. A satellite gives its own address as the label."""
        now = time.time()
        self.joins = [t for t in self.joins if t > now - 3600]
        if self.shut.exists():
            raise Bad(403, "No new players right now. Try again another day.")
        if len(self.joins) >= JOINS:
            raise Bad(429, "Too many players are joining right now. Try again in an hour.")
        free = [p for p in self.players.values() if not p["invited"]]
        if len(free) >= PLAYERS:  # who has not played for 90 days makes room, or within an hour of joining
            due = lambda p: p["seen"] + 90 * 86400 if p.get("seen") else p["created"] + 3600
            idle = min(free, key=due)
            if due(idle) > now:
                raise Bad(429, "The scoreboard is full right now. Try again another day.")
            self.drop(idle)
        self.joins.append(now)
        p = self.add(text(label, 80), public=public)
        return {"id": p["id"], "token": p["token"]}

    def sync(self, p: dict, body: dict) -> dict:
        p["state"], p["seen"] = clean(body, self.known), int(time.time())
        self.login(p)
        self.put(p)
        ssh = self.ssh(p)
        # `approved`: a game before 0.4 heeds nothing without it
        return {"latest": self.build, "approved": True, "public": p["public"], **({"ssh": ssh} if ssh else {})}

    def login(self, p: dict) -> None:
        """A login name on the Lighthouse for who may go there, once the game has asked their name."""
        name = (p["state"] or {}).get("name")
        if p["lighthouse"] and name and not p.get("user"):
            p["user"] = unix(name, {q.get("user", "") for q in self.players.values()}, p["id"])

    def ssh(self, p: dict) -> dict | None:
        return {"user": p["user"], "url": self.box} if self.box and p["lighthouse"] and p.get("user") else None

    def show(self, p: dict, on: object) -> dict:
        """The player's own say in being on the scoreboard. Who came for that alone is forgotten when they leave it."""
        if not isinstance(on, bool):
            raise Bad(400, "On or off?")
        if not on and not p["invited"] and not p["label"]:
            self.drop(p)
            return {"ok": True, "gone": True}
        p["public"] = on
        self.put(p)
        return {"ok": True}

    def score(self, p: dict) -> dict:
        st = p["state"] or {}
        lvl = level(st.get("xp", 0))
        titles = self.content["titles"]
        return {
            "name": nice(st.get("name", "")),
            "level": lvl,
            "title": titles[min(lvl, len(titles)) - 1],
            "xp": st.get("xp", 0),
            "stars": sum(st.get("done", {}).values()),
        }

    def board(self, me: dict | None) -> list[dict]:
        """The best of the public ones and the reader; those the keeper let in see each other too."""
        friend = lambda p: bool(me and me["invited"] and p["invited"])
        there = [p for p in self.players.values() if p["state"] and (p["public"] or p is me or friend(p))]
        there.sort(key=lambda p: (-p["state"]["xp"], p["state"]["name"]))
        return [
            {**self.score(p), "n": n, "me": p is me, "public": p["public"]}
            for n, p in enumerate(there, 1)
            if n <= TOP or p is me or friend(p)
        ]

    def install(self, p: dict, url: str) -> str:
        return f"curl -fsSL {url}/i | sh -s -- {p['token']}"

    def view(self, p: dict, url: str) -> dict:
        """All the page shows of one player."""
        c, st = self.content, p["state"] or {}
        done, me = st.get("done", {}), self.score(p)
        lvl, fresh = me["level"], time.time() - p.get("seen", 0) < 36 * 3600
        zones = {z["id"]: z["name"] for z in c["zones"]}
        # What needs the Lighthouse shows only to who may go there or has been; a pet or badge of a zone not in the game, never.
        here = self.box and p["lighthouse"]
        shut = {z["id"] for z in c["zones"] if z.get("optional") and not here and not any(ch["id"] in done for ch in z["challenges"])}
        show = lambda x, mine: x["id"] in mine or not x.get("zone") or (x["zone"] in zones and x["zone"] not in shut)
        return {
            "build": self.build,
            "me": {
                **me,
                "approved": True,  # for a satellite before 0.4
                "played": bool(st),
                "public": p["public"],
                "lo": 30 * (lvl - 1) * lvl,
                "hi": 30 * lvl * (lvl + 1),
                "streak": st.get("streak", 0) if fresh else 0,
                "best": st.get("best", 0),
                "pet": st.get("pet", ""),
                "secs": st.get("secs", 0),
                "install": self.install(p, url),
            },
            "here": st.get("room", "").split(".")[0],
            "zones": [
                {
                    "id": z["id"],
                    "name": z["name"],
                    "tag": "bonus" if z.get("optional") else "island" if z.get("island") else "",
                    "cells": [done.get(ch["id"], 0) for ch in z["challenges"]],  # stars a challenge, 0 not done
                }
                for z in c["zones"]
                if z["id"] not in shut
            ],
            "gems": [
                {"id": g["id"], "zone": zones[g["zone"]], "q": apkg.markup(g["q"], me["name"]), "a": apkg.markup(g["a"], me["name"])}
                for g in c["gems"]
                if g["id"] in st.get("gems", [])
            ],
            "gems_total": sum(g["zone"] not in shut for g in c["gems"]),
            "pets": [
                {"id": x["id"], "art": x["art"], "have": True, "name": x["name"], "fact": x["fact"]}
                if x["id"] in st.get("pets", [])
                else {"id": x["id"], "art": x["art"], "have": False, "how": x["how"]}
                for x in c["pets"]
                if show(x, st.get("pets", []))
            ],
            "badges": [
                {"id": b["id"], "name": b["name"], "desc": b["desc"], "have": b["id"] in st.get("badges", [])}
                for b in c["badges"]
                if show(b, st.get("badges", []))
            ],
            "board": self.board(p),
        }

    def deck(self, p: dict) -> bytes:
        zones = {z["id"]: z["name"] for z in self.content["zones"]}
        st = p["state"] or {}
        gems = [{**g, "zone_name": zones[g["zone"]]} for g in self.content["gems"] if g["id"] in st.get("gems", [])]
        with self.packing:  # one at a time: this is the only slow thing here, and it is done outside the lock
            return apkg.build(gems, st.get("name") or "you")

    # -------------------------------------------------------- the keeper's

    def everyone(self, url: str) -> dict:
        """All the keeper's page shows."""
        zones = {z["id"]: z["name"] for z in self.content["zones"]}
        out = {"url": url, "box": self.box, "joining": not self.shut.exists(), "players": []}
        for p in self.players.values():  # ponytail: all of them at once, pages from here if thousands join
            st = p["state"] or {}
            row = {
                **self.score(p),
                **{k: p[k] for k in ("id", "label", "created", "invited", "lighthouse", "public")},
                "name": st.get("name", ""),
                "owner": bool(p.get("owner")),
                "seen": p.get("seen", 0),
                "zone": zones.get(st.get("room", "").split(".")[0], ""),
            }
            if p["invited"]:
                row["install"] = self.install(p, url)
            if self.key and self.box and p["lighthouse"]:  # for one who has the game from another server
                row["link"] = f"vimsy lighthouse {url} {p['token']}"
            out["players"].append(row)
        return out

    def course(self) -> dict:
        """What the game teaches, zone by zone. The line on each is the front page's (test_server.py checks it is there)."""
        front = (HERE / "pages/index.html").read_text()
        about = {name: said.strip(" .") for name, said in re.findall(r"<div><b>([^<]+)</b><p>([^<]+)", front)}
        gems: dict[str, list] = {}
        for g in self.content["gems"]:
            gems.setdefault(g["zone"], []).append({"cat": g["cat"], "t": g["t"]})
        return {"zones": [{**z, "about": about.get(z["name"], ""), "gems": gems.get(z["id"], [])} for z in self.content["zones"]]}

    def invite(self, body: dict) -> dict:
        label = text(body.get("name"), 24)
        if not label:
            raise Bad(400, "Give a name.")
        return {"ok": True, "id": self.add(label, invited=True, lighthouse=body.get("lighthouse") is True)["id"]}

    def change(self, pid: str, body: dict) -> dict:
        p = self.players.get(pid)
        if not p:
            raise Bad(404, "No such player.")
        if body.get("remove") is True:
            if p is self.owner:
                raise Bad(400, "That is you.")
            self.drop(p)
            return {"ok": True}
        new = {k: body[k] for k in ("lighthouse", "public") if isinstance(body.get(k), bool)}
        if not new:
            raise Bad(400, "Nothing to change.")
        p.update(new)
        p["invited"] = p["invited"] or p["lighthouse"]
        self.login(p)
        self.put(p)
        return {"ok": True}

    def sweep(self, pids: object) -> dict:
        """Many who joined by themselves at once."""
        for p in [self.players.get(x) for x in pids if isinstance(x, str)] if isinstance(pids, list) else []:
            if p and not p["invited"]:
                self.drop(p)
        return {"ok": True}

    # ---------------------------------------------------------- satellite

    def ask(self, path: str, token: str = "", body: dict | None = None) -> bytes:
        headers = {"Authorization": f"Bearer {token}"} if token else {}
        data = None if body is None else json.dumps(body).encode()
        if data:
            headers["Content-Type"] = "application/json"
        with urllib.request.urlopen(urllib.request.Request(self.central + path, data, headers), timeout=15) as r:
            return r.read(8 * 1024 * 1024)

    def relay(self, path: str) -> bytes:
        """Central's answer for this satellite's one player, who is asked for when there is none (any more)."""
        seat = self.state / "seat.json"
        with self.lock:
            for fresh in (False, True):
                if fresh or not seat.exists():
                    save(seat, json.loads(self.ask("/api/v1/join", body={"label": urlsplit(self.own).hostname})))
                try:
                    return self.ask(path, json.loads(seat.read_text())["token"])
                except urllib.error.HTTPError as e:
                    if e.code != 401 or fresh:
                        raise
        raise AssertionError


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "vimsy"
    disable_nagle_algorithm = True  # or a small answer waits 40 ms for the reader's ACK of its headers
    timeout = 30
    app: App

    def handle(self) -> None:
        try:
            super().handle()
        except ConnectionError:
            pass  # the reader hung up

    def log_message(self, format: str, *args: object) -> None:
        if os.environ.get("VIMSY_LOG"):
            super().log_message(format, *args)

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

    def bearer(self) -> str:
        got = self.headers.get("Authorization", "")
        return got[7:].strip() if got.startswith("Bearer ") else ""

    def body(self) -> dict:
        """The request's JSON. Caddy sends an HTTP/2 body in chunks."""

        def size(digits: bytes, base: int, had: int = 0) -> int:
            if not re.fullmatch(rb"[0-9a-fA-F]{1,16}" if base == 16 else rb"[0-9]{1,16}", digits):
                raise Bad(400, "Bad length.")
            if had + int(digits, base) > BODY:
                raise Bad(413, "Too big.")
            return int(digits, base)

        def on_time(read: bytes) -> bytes:
            if time.monotonic() > end:
                raise Bad(408, "Too slow.")
            return read

        def take(n: int) -> bytes:
            got = b""
            while more := on_time(self.rfile.read1(n - len(got))):
                got += more
            return got

        end, line = time.monotonic() + SLOW, self.rfile.readline
        # hangs up unless it is read to its end: what follows would count as the next request
        hang_up, self.close_connection = self.close_connection, True
        if coding := self.headers.get("Transfer-Encoding"):
            if coding.lower() != "chunked":
                raise Bad(400, "Bad Transfer-Encoding.")
            raw = b""
            while n := size(on_time(line(64)).split(b";")[0].strip(), 16, len(raw)):
                raw += take(n)
                line(8)
            while on_time(line(1024)) not in (b"\r\n", b"\n", b""):
                pass
        else:
            raw = take(size(self.headers.get("Content-Length", "0").encode(), 10))
        self.close_connection = hang_up
        try:
            text = raw.decode() or "{}"
            # on Alpine a thread's stack ends, and the server with it, before json would raise RecursionError
            value = json.loads(text) if depth(text) <= DEEP else None
        except ValueError:
            value = None
        if not isinstance(value, dict):
            raise Bad(400, "Send a JSON object.")
        return value

    def url(self) -> str:
        """This server's address as players reach it: set, or as this request named it."""
        if self.app.own:
            return self.app.own
        host = self.headers.get("Host", "")
        if not HOST.fullmatch(host):
            raise Bad(400, "Bad Host.")
        scheme = "https" if self.headers.get("X-Forwarded-Proto") == "https" else "http"
        return f"{scheme}://{host}"

    def answer(self, status: int, body: object = b"", kind: str = "application/json", headers: dict | None = None) -> None:
        if callable(body):
            body = body()
        if isinstance(body, (dict, list)):
            body = json.dumps(body)
        data = body if isinstance(body, bytes) else str(body).encode()
        headers = {"Content-Type": kind, "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff", **(headers or {})}
        if not self.app.edge:
            headers["X-Frame-Options"] = "DENY"  # LifeOS's edge has a rule of its own, so its hub can show a page
        if kind.startswith("text/") and len(data) > 1024:  # never what holds a token: its size would tell of it
            headers["Vary"] = "Accept-Encoding"
            if "gzip" in self.headers.get("Accept-Encoding", ""):
                data, headers["Content-Encoding"] = squeeze(data), "gzip"
        self.send_response(status)
        for k, v in {**headers, "Content-Length": len(data)}.items():
            self.send_header(k, str(v))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(data)

    def do_GET(self) -> None:
        try:
            self.sent = {}
            if self.command == "POST":
                self.sent = self.body()  # before the lock: a slow sender holds nobody up
            elif self.headers.get("Transfer-Encoding") or self.headers.get("Content-Length", "0") != "0":
                self.close_connection = True  # nobody reads that body
            method, path = "POST" if self.command == "POST" else "GET", urlsplit(self.path).path
            if (method, path) == ("GET", "/healthz"):
                return self.answer(200, "ok", "text/plain")
            with self.app.lock:
                found = self.satellite(method, path) if self.app.satellite else self.central(method, path)
            self.answer(*found)
        except Bad as e:
            self.answer(e.status, {"error": e.error})
        except Exception as e:
            if not (self.app.satellite and isinstance(e, (OSError, ValueError, KeyError))):
                raise
            self.answer(200, {"offline": True})  # central did not answer, or not as expected

    do_HEAD = do_POST = do_GET

    def page(self, path: str) -> tuple:
        html, headers = self.app.pages[path]
        return 200, html.replace(b"@URL@", self.url().encode()), "text/html; charset=utf-8", headers

    def satellite(self, method: str, path: str) -> tuple:
        match method, path:
            case "GET", "/":
                return 302, "", "text/plain", {"Location": "/play"}
            case "GET", "/play":
                return self.page(path)
            case "GET", "/api/view" if self.signed():
                return 200, self.app.relay("/api/v1/view")
            case "GET", "/api/deck" if self.signed():
                return 200, self.app.relay("/api/v1/deck"), *DECK
        raise Bad(404, "Not here.")

    def signed(self) -> bool:
        """LifeOS's owner, by its login."""
        return bool(self.headers.get("X-LifeOS-User")) and self.app.from_edge(self.client_address[0])

    def central(self, method: str, path: str) -> tuple:
        app, token = self.app, self.bearer()
        if path == "/admin" or path.startswith("/admin/"):
            return self.keeper(method, path)
        match method, path:
            case "GET", "/" | "/me" | "/play":
                return self.page(path)
            case "GET", "/i":
                return 200, app.script.replace("@URL@", self.url()), "text/plain; charset=utf-8"
            case "GET", "/dl/vimsy.tar.gz":
                return 200, app.tar, "application/gzip"
            case "GET", "/api/v1/version":
                return 200, {"latest": app.build}
            case "POST", "/api/v1/join":
                return 200, app.join(self.sent.get("label"), self.sent.get("public") is True)
            case "GET", _ if path in app.site:
                kind = mimetypes.guess_type(path)[0] or "application/octet-stream"
                return 200, app.site[path], kind, {"Cache-Control": "public, max-age=86400"}

        # LifeOS's owner is a player too, with a page behind the login as every guest has. Else a token says who asks.
        if path in ("/api/view", "/api/deck"):
            me, path = app.owner if self.signed() else None, path.replace("/api/", "/api/v1/")
        else:
            me = app.by_token(token)
            if (method, path) == ("GET", "/api/v1/board") and (me or not token):
                return 200, {"rows": app.board(me)}
        if not me:
            raise Bad(401, "Unknown token.") if path.startswith("/api/v1/") else Bad(404, "Not here.")
        match method, path:
            case "GET", "/api/v1/view":
                return 200, app.view(me, self.url())
            case "GET", "/api/v1/deck":
                return 200, lambda: app.deck(me), *DECK
            case "GET", "/api/v1/me":
                return 200, {k: me.get(k) for k in ("id", "user", "key", "lighthouse")}
            case "POST", "/api/v1/sync":
                return 200, app.sync(me, self.sent)
            case "POST", "/api/v1/public":
                return 200, app.show(me, self.sent.get("on"))
            case "POST", "/api/v1/key":
                if not me["lighthouse"]:
                    raise Bad(403, "The keeper of this server has not let you in at the Lighthouse.")
                me["key"] = public_key(self.sent.get("key"))
                app.put(me)
                return 200, {"ok": True, "ssh": app.ssh(me)}
        raise Bad(404, "Not here.")

    def keeper(self, method: str, path: str) -> tuple:
        """The keeper's page and its calls. Under LifeOS they have an address of their own, so that nothing on the
        public one can reach them; elsewhere the page asks for the admin key."""
        app = self.app
        if app.edge:
            if self.headers.get("Host", "").split(".")[0] != ADMIN or not self.signed():
                raise Bad(404, "Not here.")
        elif (method, path) != ("GET", "/admin") and not hmac.compare_digest(self.bearer().encode(), app.key.encode()):
            raise Bad(401, "Not the admin key.")
        match method, path.split("/")[2:]:
            case "GET", []:
                return self.page("/admin")
            case "GET", ["api"]:
                return 200, app.everyone(self.url())
            case "GET", ["api", "course"]:
                return 200, app.course()
            case "POST", ["api"] if isinstance(self.sent.get("joining"), bool):
                app.shut.unlink(missing_ok=True) if self.sent["joining"] else app.shut.touch()
                return 200, {"ok": True}
            case "POST", ["api", "players"]:
                return 200, app.invite(self.sent)
            case "POST", ["api", "players", pid]:
                return 200, app.change(pid, self.sent)
            case "POST", ["api", "remove"]:
                return 200, app.sweep(self.sent.get("ids"))
        raise Bad(404, "Not here.")


class Server(ThreadingHTTPServer):
    """Hangs up on callers past CALLERS: each has a thread, and holds memory while it waits."""

    request_queue_size = 128

    def server_bind(self) -> None:
        self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_SNDBUF, QUEUE)  # whoever it accepts has the same
        super().server_bind()

    def process_request(self, request, client_address) -> None:
        if threading.active_count() > CALLERS:
            return self.shutdown_request(request)
        super().process_request(request, client_address)


def serve(app: App, bind: str, port: int) -> Server:
    return Server((bind, port), type("Bound", (Handler,), {"app": app}))


def main() -> None:
    app, env = App.from_env(), os.environ
    bind = env.get("VIMSY_BIND") or ("0.0.0.0" if env.get("LIFEOS_ID") else "127.0.0.1")
    server = serve(app, bind, int(env.get("PORT", "8080")))
    if not app.satellite and app.key:
        print(f"Keeper's page: {app.own or 'http://%s:%s' % server.server_address}/admin#key={app.key}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
