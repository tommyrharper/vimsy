"""An Anki deck (.apkg) of gems, with the standard library alone: the game builds one on the player's
computer, the server builds the same one for the page.

    python3 apkg.py OUT.apkg < {"name": "Ada", "gems": [{"id", "zone", "q", "a"}, ...]}

Ids never change, so importing a later deck adds only the new cards and keeps what the player edited.
"""

from __future__ import annotations

import hashlib
import html
import io
import json
import re
import sqlite3
import sys
import tempfile
import zipfile
from pathlib import Path

DECK, MODEL, BORN = 1767225600001, 1767225600002, 1767225600  # ids for ever; BORN is 2026-01-01
CSS = """.card { font: 20px/1.5 -apple-system, "Segoe UI", sans-serif; text-align: center; color: #e8e6f0;
  background: #1a1b2e; padding: 1.5em 1em; }
code { font: 0.9em ui-monospace, Menlo, Consolas, monospace; background: #2c2e4a; color: #ffd166;
  padding: 0.1em 0.35em; border-radius: 4px; white-space: pre-wrap; }
b { color: #7ee0c3; }
hr#answer { border: 0; border-top: 2px dashed #4a4d78; margin: 1.2em 0; }
.zone { font-size: 0.6em; letter-spacing: 0.15em; text-transform: uppercase; color: #8a8cb8; margin-top: 2em; }"""
SCHEMA = """
create table col (id integer primary key, crt integer not null, mod integer not null, scm integer not null,
  ver integer not null, dty integer not null, usn integer not null, ls integer not null, conf text not null,
  models text not null, decks text not null, dconf text not null, tags text not null);
create table notes (id integer primary key, guid text not null, mid integer not null, mod integer not null,
  usn integer not null, tags text not null, flds text not null, sfld integer not null, csum integer not null,
  flags integer not null, data text not null);
create table cards (id integer primary key, nid integer not null, did integer not null, ord integer not null,
  mod integer not null, usn integer not null, type integer not null, queue integer not null,
  due integer not null, ivl integer not null, factor integer not null, reps integer not null,
  lapses integer not null, left integer not null, odue integer not null, odid integer not null,
  flags integer not null, data text not null);
create table revlog (id integer primary key, cid integer not null, usn integer not null, ease integer not null,
  ivl integer not null, lastIvl integer not null, factor integer not null, time integer not null,
  type integer not null);
create table graves (usn integer not null, oid integer not null, type integer not null);
create index ix_notes_usn on notes (usn);
create index ix_cards_usn on cards (usn);
create index ix_revlog_usn on revlog (usn);
create index ix_cards_nid on cards (nid);
create index ix_cards_sched on cards (did, queue, due);
create index ix_revlog_cid on revlog (cid);
create index ix_notes_csum on notes (csum);
"""


def markup(text: str, name: str = "friend") -> str:
    """The game's `code`, *emphasis* and {{name}} as HTML."""
    out = []
    for i, part in enumerate(text.replace("{{name}}", name).split("`")):
        part = html.escape(part, quote=False)
        out.append(f"<code>{part}</code>" if i % 2 else re.sub(r"\*([^*]+)\*", r"<b>\1</b>", part))
    return "".join(out).replace("\n", "<br>")


def number(guid: str) -> int:
    return BORN * 1000 + int(hashlib.sha1(guid.encode()).hexdigest()[:10], 16) % 10**11


def deck(col: dict) -> dict:
    return {
        "id": col["id"], "name": col["name"], "mod": BORN, "usn": -1, "lrnToday": [0, 0], "revToday": [0, 0],
        "newToday": [0, 0], "timeToday": [0, 0], "collapsed": False, "browserCollapsed": True, "desc": "",
        "dyn": 0, "conf": 1, "extendNew": 0, "extendRev": 50,
    }  # fmt: skip


def field(name: str, ord: int) -> dict:
    return {"name": name, "ord": ord, "sticky": False, "rtl": False, "font": "Arial", "size": 20, "media": []}


def build(gems: list[dict], name: str = "friend") -> bytes:
    """`gems`: each `id`, `zone`, `q` and `a`, in the order the cards should come."""
    model = {
        "id": MODEL, "name": "Vimsy", "type": 0, "mod": BORN, "usn": -1, "sortf": 0, "did": DECK, "css": CSS,
        "flds": [field("Front", 0), field("Back", 1), field("Zone", 2)],
        "tmpls": [{
            "name": "Card 1", "ord": 0, "did": None, "bqfmt": "", "bafmt": "",
            "qfmt": '{{Front}}<div class="zone">{{Zone}}</div>',
            "afmt": '{{Front}}<hr id="answer">{{Back}}<div class="zone">{{Zone}}</div>',
        }],
        "latexPre": "\\documentclass[12pt]{article}\n\\begin{document}", "latexPost": "\\end{document}",
        "latexsvg": False, "req": [[0, "any", [0]]], "tags": [], "vers": [],
    }  # fmt: skip
    conf = {
        "activeDecks": [1], "addToCur": True, "collapseTime": 1200, "curDeck": 1, "curModel": str(MODEL),
        "dueCounts": True, "estTimes": True, "newBury": True, "newSpread": 0, "nextPos": 1,
        "sortBackwards": False, "sortType": "noteFld", "timeLim": 0,
    }  # fmt: skip
    dconf = {
        "autoplay": True, "id": 1, "maxTaken": 60, "mod": 0, "name": "Default", "replayq": True, "timer": 0,
        "usn": 0, "lapse": {"delays": [10], "leechAction": 0, "leechFails": 8, "minInt": 1, "mult": 0},
        "new": {"bury": True, "delays": [1, 10], "initialFactor": 2500, "ints": [1, 4, 7], "order": 1,
                "perDay": 20, "separate": True},
        "rev": {"bury": True, "ease4": 1.3, "fuzz": 0.05, "ivlFct": 1, "maxIvl": 36500, "minSpace": 1,
                "perDay": 100},
    }  # fmt: skip
    decks = {"1": deck({"id": 1, "name": "Default"}), str(DECK): deck({"id": DECK, "name": "Vimsy"})}
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "collection.anki2"
        db = sqlite3.connect(path)
        db.executescript(SCHEMA)
        db.execute(
            "insert into col values (1, ?, ?, ?, 11, 0, 0, 0, ?, ?, ?, ?, '{}')",
            (BORN, BORN * 1000, BORN * 1000, *(json.dumps(x) for x in (conf, {str(MODEL): model}, decks, {"1": dconf}))),
        )
        for i, g in enumerate(gems):
            guid, front = f"vimsy-{g['id']}", markup(g["q"], name)
            plain = html.unescape(re.sub(r"<[^>]+>", "", front))
            zone = html.escape(g.get("zone_name") or g["zone"])
            db.execute(
                "insert into notes values (?, ?, ?, ?, -1, ?, ?, ?, ?, 0, '')",
                (number(guid), guid, MODEL, BORN, f" vimsy vimsy::{g['zone']} ",
                 "\x1f".join((front, markup(g["a"], name), zone)), plain,
                 int(hashlib.sha1(plain.encode()).hexdigest()[:8], 16)),
            )  # fmt: skip
            db.execute(
                "insert into cards values (?, ?, ?, 0, ?, -1, 0, 0, ?, 0, 0, 0, 0, 0, 0, 0, 0, '')",
                (number(guid) + 1, number(guid), DECK, BORN, i + 1),
            )
        db.commit()
        db.close()
        out = io.BytesIO()
        with zipfile.ZipFile(out, "w") as z:
            # a fixed date: the same gems give the same bytes
            for name, data in (("collection.anki2", path.read_bytes()), ("media", b"{}")):
                z.writestr(zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0)), data, zipfile.ZIP_DEFLATED)
        return out.getvalue()


if __name__ == "__main__":
    asked = json.load(sys.stdin)
    Path(sys.argv[1]).write_bytes(build(asked["gems"], asked.get("name") or "friend"))
