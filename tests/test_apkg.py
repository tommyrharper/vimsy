"""python3 tests/test_apkg.py. The real Anki library reading a deck is checked by hand:
docs/server.md says how."""

import io
import sqlite3
import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import apkg

GEMS = [
    {"id": "cove.hjkl", "zone": "cove", "zone_name": "Pebble Cove", "q": "Which keys walk, {{name}}?", "a": "`h` `j`\n*left*, down"},
    {"id": "cove.bit", "zone": "cove", "q": "Is `2 * 3 < 7` & true?", "a": "Yes <b>"},
]

assert apkg.markup("a `x*y` *b* <i> {{name}}", "Ada") == "a <code>x*y</code> <b>b</b> &lt;i&gt; Ada"
assert apkg.markup("one\ntwo") == "one<br>two"

made = apkg.build(GEMS, "Ada")
assert made == apkg.build(GEMS, "Ada"), "the same gems must give the same bytes"
with zipfile.ZipFile(io.BytesIO(made)) as z, tempfile.TemporaryDirectory() as tmp:
    assert sorted(z.namelist()) == ["collection.anki2", "media"]
    z.extract("collection.anki2", tmp)
    db = sqlite3.connect(Path(tmp) / "collection.anki2")
    notes = db.execute("select id, guid, flds, tags, sfld from notes order by rowid").fetchall()
    assert [n[1] for n in notes] == ["vimsy-cove.hjkl", "vimsy-cove.bit"]
    assert notes[0][2].split("\x1f") == ["Which keys walk, Ada?", "<code>h</code> <code>j</code><br><b>left</b>, down", "Pebble Cove"]
    assert notes[1][2].split("\x1f") == ["Is <code>2 * 3 &lt; 7</code> &amp; true?", "Yes &lt;b&gt;", "cove"]
    assert notes[1][4] == "Is 2 * 3 < 7 & true?"
    assert notes[0][3] == " vimsy vimsy::cove "
    cards = db.execute("select nid, did, due from cards order by due").fetchall()
    assert [c[0] for c in cards] == [n[0] for n in notes] and {c[1] for c in cards} == {apkg.DECK}
    db.close()

# a later, longer deck keeps the ids of the cards an earlier one had
assert apkg.number("vimsy-cove.hjkl") == notes[0][0]
print("ok apkg")
