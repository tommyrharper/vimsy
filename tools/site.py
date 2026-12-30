#!/usr/bin/env python3
"""Take the public page's and the README's pictures again, into server/site/:
the game being played (a gif, and a still png), the logo and the share image.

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

# The steps are those of tools/shot.py: what is typed, +NAME starts the film, @NAME takes the still.
SCREENS = {
    'world': ('town.gate', [
        '~900', '<Esc>', '~2500', '+world', '~900', 'llll', '~100', '@world', 'k', '~3000', '<Enter>', '~3200', '<Enter>', '~500',
        '22l', '~4500', '<Enter>', '~600', 'fd', '~4500', '<Enter>', '~3800']),
    'code': ('lagoon.lanterns', [
        '~900', '<Esc>', '~300', '+code', '~900', ':w<Enter>', '~1700', 'kf3s1, 9<Esc>', '~400', 'j0fccwlantern<Esc>', '~500',
        ':w<Enter>', '~100', '@code', '~3500']),
    'shell': ('town.walk', [
        '~1200', 'pwd<Enter>', '~300', '<C-l>', '~300', '+shell', '~900', 'ls<Enter>', '~900', 'cd market<Enter>', '~700', 'ls<Enter>', '~900',
        'cd stalls<Enter>', '~800', 'ls<Enter>', '~900', 'cd ..<Enter>', '~2500', '@shell']),
    'git': ('grove.branch', [
        '~1200', 'cd nest<Enter>', '~300', '+git', '~900', 'git branch treehouse<Enter>', '~700', 'git branch<Enter>', '~800', 'git switch treehouse<Enter>', '~600', '@git',
        'echo rope swing >> plan.txt<Enter>', '~500', 'git add plan.txt<Enter>', '~500', 'git commit -m "Rope swing"<Enter>', '~3000']),
    'pets': ('lagoon.shore', [
        '~900', '<Esc>', 'llllllj', '~900', '<Enter>', '<Enter>', '~300', 'khhhh', '~4500', '+pets', '~900', '<Space>', '~700', 'p', '~900', '@pets',
        'jjjjjjjjjj', '~400', '<Enter>', '~1400', '/moon<Enter>', '~900', '/rush<Enter>', '~700', 'h', '~900', '/dusk<Enter>', '~2500']),
    'chest': ('lagoon.shore', [
        '~900', '<Esc>', '~2500', '+chest', '~900', '<Space>', '~700', 'c', '~1500', '@chest', *['<C-d>', '~1800'] * 3, '~1000']),
}

SHARE = '''<!doctype html><meta charset=utf-8><style>%s
body{width:1200px;height:630px;overflow:hidden;position:relative}
#l{position:absolute;left:64px;top:52px;width:430px} #l svg{display:block;width:100%%}
h1{position:absolute;left:572px;top:50px;font-size:44px;line-height:1.25;color:var(--cream)}
div~div{position:absolute;left:64px;top:206px;width:1072px;height:424px;background:url(file://%s) -166px -139px/1400px}
</style><div id=l></div><h1>Learn to program<br>by playing.</h1><div></div>
<script>%s;document.getElementById('l').append(logo())</script>'''

# On a card of its own: gold letters are lost on a white page.
LOGO = '''() => {
  const svg = document.querySelector('#l svg')
  for (const r of svg.children) r.setAttribute('fill', getComputedStyle(r).fill)
  svg.insertAdjacentHTML('afterbegin', '<rect x="-5" y="-4" width="49.6" height="18.6" rx="1.2" fill="#1a1b26" shape-rendering="auto"/>')
  svg.setAttribute('viewBox', '-5 -4 49.6 18.6')
  return new XMLSerializer().serializeToString(svg)
}'''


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
    subprocess.run([sys.executable, 'tools/shot.py', f'{tmp}/{name}', '--scale', '2', '--env', 'VIMSY_WARP=' + at, *steps],
                   cwd=ROOT, check=True)
    shutil.copy(f'{tmp}/{name}/{name}.gif', OUT)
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
        with open(OUT + '/logo.svg', 'w') as f:
            f.write(page.evaluate(LOGO) + '\n')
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
    for file in sorted(os.listdir(OUT)):
        print(file, os.path.getsize(f'{OUT}/{file}'))


if __name__ == '__main__':
    main()
