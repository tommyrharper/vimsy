"""python3 tests/test_content.py: server/content.json is what tools/export.lua writes from the zones as they are now."""

import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

with tempfile.TemporaryDirectory() as tmp:
    out = Path(tmp) / "content.json"
    env = {**os.environ, "HOME": tmp, "VIMSY_HOME": tmp + "/.vimsy", "EXPORT_OUT": str(out)}
    for k in ("VIMSY_ZONES", "VIMSY_MODULES", "VIMSY_CHECK"):
        env.pop(k, None)
    subprocess.run(
        ["nvim", "--clean", "--headless", "--cmd", "let g:vimsy_nostart = 1", "-u", "init.lua", "-c", "luafile tools/export.lua"],
        cwd=ROOT, env=env, timeout=60, check=True, capture_output=True,
    )
    if out.read_text() != (ROOT / "server/content.json").read_text():
        sys.exit("server/content.json is stale. Run: nvim --clean --headless --cmd 'let g:vimsy_nostart = 1' -u init.lua -c 'luafile tools/export.lua'")
print("ok   content")
