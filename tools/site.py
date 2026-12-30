#!/usr/bin/env python3
"""Take the public page's pictures again: real screens of the game and the share image, into server/site/.

  uv run --no-project --with playwright --with matplotlib --with pillow python tools/site.py [NAME...]
"""
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = ROOT + '/server/site'

# Robin has finished every zone before the one the picture is from.
SAVE = '''
local Sv, D, U = require('vimsy.save'), require('vimsy.data'), require('vimsy.util')
Sv.load()
local S, n = Sv.S, 0
S.name = 'Robin'
require('vimsy').warp(vim.env.AT, true)
local at = D.zone[D.room[S.room].zone].n
for _, z in ipairs(D.zones) do
  if z.n < at then
    n = n + 1
    for _, c in ipairs(z.challenges) do S.done[c.id].stars = #c.id % 4 == 0 and 2 or 3 end
    for _, g in ipairs(z.gems) do S.gems[g.id] = os.time() end
    for _, r in ipairs(z.rooms) do
      for row, line in ipairs(r.map) do
        for col, ch in ipairs(U.chars(line)) do
          if ch == '*' then S.flags[r.id .. ':' .. row .. ':' .. col] = true end
        end
      end
    end
  end
end
for i, id in ipairs({ 'tab', 'queue', 'echo', 'stack', 'root', 'branch' }) do S.pets[id] = i <= n and os.time() or nil end
S.pet, S.xp, S.streak.n, S.streak.best = 'tab', 180 * n + 40, 6, 6
Sv.save()
vim.cmd('qall!')
'''

SCREENS = {
    'world': ('town.gate', ['~900', '<Esc>', '~300', 'lllllll', '~2500']),
    'code': ('lagoon.lanterns', ['~900', '<Esc>', 'kf3s1, 9<Esc>j0fccwlantern<Esc>', '~200', ':w<Enter>', '~350']),
    'shell': ('town.walk', ['~1200', 'pwd<Enter>', '~400', 'ls<Enter>', '~400', 'cd market<Enter>', '~400', 'ls<Enter>', '~400', 'cd stalls<Enter>', '~400']),
    'git': ('grove.branch', ['~1200', 'cd nest<Enter>', '~400', 'git branch treehouse<Enter>', '~500', 'git branch<Enter>', '~500', 'git switch treehouse<Enter>', '~500']),
    'pets': ('lagoon.shore', ['~900', '<Esc>', '~300', '<Space>p', '~400']),
    'chest': ('lagoon.shore', ['~900', '<Esc>', '~300', '<Space>c', '~400']),
}

SHARE = '''<!doctype html><meta charset=utf-8><style>%s
body{width:1200px;height:630px;overflow:hidden;position:relative}
#l{position:absolute;left:64px;top:52px;width:430px} #l svg{display:block;width:100%%}
h1{position:absolute;left:572px;top:50px;font-size:44px;line-height:1.25;color:var(--cream)}
div~div{position:absolute;left:64px;top:206px;width:1072px;height:424px;background:url(file://%s) -166px -139px/1400px}
</style><div id=l></div><h1>Learn to program<br>by playing.</h1><div></div>
<script>%s;document.getElementById('l').append(logo())</script>'''


def read(path):
    with open(ROOT + '/' + path) as f:
        return f.read()


def screen(tmp, name):
    at, steps = SCREENS[name]
    home = f'{tmp}/{name}/home'
    os.makedirs(home)
    seed = f'{tmp}/{name}/save.lua'
    with open(seed, 'w') as f:
        f.write(SAVE)
    subprocess.run(['nvim', '--clean', '--headless', '--cmd', 'let g:vimsy_nostart = 1', '-u', 'init.lua', '-c', 'luafile ' + seed],
                   cwd=ROOT, check=True, env={**os.environ, 'AT': at, 'VIMSY_HOME': home, 'HOME': home})
    subprocess.run([sys.executable, 'tools/shot.py', f'{tmp}/{name}', '--scale', '2', '--env', 'VIMSY_WARP=' + at, *steps, '@' + name],
                   cwd=ROOT, check=True)
    small(f'{tmp}/{name}/{name}.png', f'{OUT}/{name}.png')


def small(src, dst):
    from PIL import Image
    Image.open(src).convert('RGB').quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(dst, optimize=True)


def share(tmp):
    from playwright.sync_api import sync_playwright
    doc = f'{tmp}/share.html'
    with open(doc, 'w') as f:
        f.write(SHARE % (read('server/pages/base.css'), OUT + '/world.png', read('server/pages/base.js')))
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path=shutil.which('chromium'))
        page = b.new_page(viewport={'width': 1200, 'height': 630})
        page.goto('file://' + doc)
        page.screenshot(path=f'{tmp}/share.png')
        b.close()
    small(f'{tmp}/share.png', OUT + '/share.png')


def main():
    names = sys.argv[1:] or [*SCREENS, 'share']
    os.makedirs(OUT, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        with ThreadPoolExecutor() as pool:
            list(pool.map(lambda n: screen(tmp, n), [n for n in names if n != 'share']))
        if 'share' in names:
            share(tmp)
    for n in names:
        print(n, os.path.getsize(f'{OUT}/{n}.png'))


if __name__ == '__main__':
    main()
