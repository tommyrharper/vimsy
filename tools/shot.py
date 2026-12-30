#!/usr/bin/env python3
"""Play the game in a real terminal (tmux) with real keys and save what the screen shows.

  uv run --no-project --with playwright --with matplotlib --with pillow python tools/shot.py OUT_DIR [options] STEP...

STEP is text to type, with <Enter> <Esc> <Space> <Tab> <BS> <Up> <F1> <C-x> for other keys,
or @name (save OUT_DIR/name.txt and name.png), or ~500 (wait that many ms),
or +name (film the steps after it into OUT_DIR/name.gif, typed at a person's pace).
The game in it never finds a server, unless its home has a config.json that names one.
Options: --size 80x24, --home DIR (VIMSY_HOME, default OUT_DIR/home), --env K=V (HOME defaults to OUT_DIR/userhome),
--cmd CMD, --256, --nopng, --scale 2 (pixels per point),
--bg (also save name.bg.txt, a map of every cell's background colour).
"""
import html
import io
import os
import random
import re
import shutil
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEYS = {'Enter': 'Enter', 'CR': 'Enter', 'Esc': 'Escape', 'Space': 'Space', 'Tab': 'Tab', 'BS': 'BSpace',
        'Up': 'Up', 'Down': 'Down', 'Left': 'Left', 'Right': 'Right', 'F1': 'F1', 'Del': 'DC', 'lt': '<'}
BASE = ['#1d1f2b', '#f7768e', '#9ece6a', '#e0af68', '#7aa2f7', '#bb9af7', '#7dcfff', '#c0caf5',
        '#565f89', '#ff8fa3', '#b9f27c', '#ffc777', '#8db0ff', '#c8a6ff', '#a4daff', '#ffffff']


def xterm(n):
    if n < 16:
        return BASE[n]
    if n < 232:
        n -= 16
        v = [0, 95, 135, 175, 215, 255]
        return '#%02x%02x%02x' % (v[n // 36], v[n // 6 % 6], v[n % 6])
    g = 8 + (n - 232) * 10
    return '#%02x%02x%02x' % (g, g, g)


PLAIN = dict(fg=None, bg=None, b=False, i=False, u=False, r=False)


def cells(line, st, cols):
    """One captured line -> [(char, style)] and the style it ends in: tmux carries it over to the next line."""
    out, pos = [], 0
    for m in re.finditer(r'\x1b\[([0-9;:]*)m|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b\[[0-9;?]*[A-Za-z]', line):
        for ch in line[pos:m.start()]:
            out.append((ch, dict(st)))
        pos = m.end()
        if m.group(1) is None:
            continue
        p = [int(x) if x else 0 for x in re.split('[;:]', m.group(1))] or [0]
        i = 0
        while i < len(p):
            c = p[i]
            if c == 0:
                st = dict(PLAIN)
            elif c == 1:
                st['b'] = True
            elif c == 3:
                st['i'] = True
            elif c == 4:
                st['u'] = True
            elif c == 7:
                st['r'] = True
            elif c == 22:
                st['b'] = False
            elif c == 23:
                st['i'] = False
            elif c == 24:
                st['u'] = False
            elif c == 27:
                st['r'] = False
            elif c in (38, 48):
                key = 'fg' if c == 38 else 'bg'
                if p[i + 1] == 5:
                    st[key] = xterm(p[i + 2])
                    i += 2
                else:
                    st[key] = '#%02x%02x%02x' % tuple(p[i + 2:i + 5])
                    i += 4
            elif 30 <= c <= 37:
                st['fg'] = BASE[c - 30]
            elif 90 <= c <= 97:
                st['fg'] = BASE[c - 82]
            elif 40 <= c <= 47:
                st['bg'] = BASE[c - 40]
            elif 100 <= c <= 107:
                st['bg'] = BASE[c - 92]
            elif c == 39:
                st['fg'] = None
            elif c == 49:
                st['bg'] = None
            i += 1
    for ch in line[pos:]:
        out.append((ch, dict(st)))
    out += [(' ', dict(st))] * (cols - len(out))
    return out, st


def grid(lines, cols):
    st, rows = dict(PLAIN), []
    for line in lines:
        row, st = cells(line, st, cols)
        rows.append(row)
    return rows


def page(lines, cols, cursor):
    import matplotlib
    fonts = matplotlib.get_data_path() + '/fonts/ttf/DejaVuSansMono'
    rows = []
    for y, row in enumerate(grid(lines, cols)):
        spans = []
        for x, (ch, st) in enumerate(row):
            fg, bg = st['fg'] or '#c8cee6', st['bg'] or '#14151f'
            if st['r']:
                fg, bg = bg, fg
            css = f'color:{fg};background:{bg};'
            if st['b']:
                css += 'font-weight:bold;'
            if st['i']:
                css += 'font-style:italic;'
            if st['u']:
                css += 'text-decoration:underline;'
            if (x, y) == cursor:
                css += 'box-shadow:inset 0 0 0 1px #fff;'
            spans.append(f'<b style="{css}">{html.escape(ch)}</b>')
        rows.append(''.join(spans))
    return f'''<!doctype html><meta charset=utf-8><style>
@font-face{{font-family:M;src:url(file://{fonts}.ttf)}}
@font-face{{font-family:M;font-weight:bold;src:url(file://{fonts}-Bold.ttf)}}
@font-face{{font-family:M;font-style:italic;src:url(file://{fonts}-Oblique.ttf)}}
body{{margin:0;background:#000}}
#t{{display:inline-block;font:14px/16px M;white-space:pre}}
#t div{{height:16px}}
#t b{{display:inline-block;width:1ch;height:16px;font-weight:normal;overflow:hidden;vertical-align:top}}
</style><div id=t>{''.join(f'<div>{r}</div>' for r in rows)}</div>'''


def gif(path, film, end, draw):
    """film: [(when, screen)]. All frames share one palette, so that each holds only what changed."""
    from PIL import Image

    def image(screen):
        return Image.open(io.BytesIO(drawn[screen])).convert('RGB')

    drawn = {screen: draw(screen) for screen in {screen: 0 for _, screen in film}}
    some = [image(screen) for screen in list(drawn)[::-(-len(drawn) // 12)]]
    wall = Image.new('RGB', (some[0].width, some[0].height * len(some)))
    for i, one in enumerate(some):
        wall.paste(one, (0, i * one.height))
    colours = wall.quantize(255, dither=Image.Dither.NONE)
    flat = {screen: image(screen).quantize(palette=colours, dither=Image.Dither.NONE) for screen in drawn}
    times = [when for when, _ in film] + [end]
    first, *rest = [flat[screen] for _, screen in film]
    first.save(path, save_all=True, append_images=rest, loop=0, disposal=1,
               duration=[round((b - a) * 100) * 10 for a, b in zip(times, times[1:])])


def main():
    args = sys.argv[1:]
    out = os.path.abspath(args.pop(0))
    size, home, env, cmd, png, steps = '80x24', None, {'COLORTERM': 'truecolor'}, ROOT + '/bin/vimsy', True, []
    bgmap, scale = False, 1
    while args:
        a = args.pop(0)
        if a == '--size':
            size = args.pop(0)
        elif a == '--home':
            home = os.path.abspath(args.pop(0))
        elif a == '--env':
            k, v = args.pop(0).split('=', 1)
            env[k] = v
        elif a == '--cmd':
            cmd = args.pop(0)
        elif a == '--256':
            env.pop('COLORTERM')
        elif a == '--scale':
            scale = int(args.pop(0))
        elif a == '--nopng':
            png = False
        elif a == '--bg':
            bgmap = True
        else:
            steps.append(a)
    os.makedirs(out, exist_ok=True)
    env['VIMSY_HOME'] = home or out + '/home'
    # Never the real home folder: a `real` mission would write there.
    env.setdefault('HOME', out + '/userhome')
    os.makedirs(env['HOME'], exist_ok=True)
    os.makedirs(env['VIMSY_HOME'], exist_ok=True)
    if not os.path.exists(env['VIMSY_HOME'] + '/config.json'):
        with open(env['VIMSY_HOME'] + '/config.json', 'w') as f:
            f.write('{"server": "http://127.0.0.1:9"}')
    cols, rows = map(int, size.split('x'))
    sock = f'vimsy-shot-{os.getpid()}'
    conf = out + '/tmux.conf'
    with open(conf, 'w') as f:
        f.write('set -g status off\nset -g default-terminal tmux-256color\nset -sg escape-time 10\n')

    def tmux(*a):
        return subprocess.run(['tmux', '-L', sock, '-f', conf, *a], capture_output=True, text=True).stdout

    e = [x for k, v in env.items() for x in ('-e', f'{k}={v}')]
    clean = {k: v for k, v in os.environ.items() if k not in ('COLORTERM', 'TMUX', 'VIMSY_TEST', 'VIMSY_HOME')}
    subprocess.run(['tmux', '-L', sock, '-f', conf, 'new-session', '-d', '-x', str(cols), '-y', str(rows), *e, cmd],
                   env=clean, check=True)
    shots, film, title, pace = [], None, None, random.Random(1)

    def look():
        """The screen once it holds still: its lines, and where the cursor is."""
        now = None
        for _ in range(9):
            was, now = now, tmux('capture-pane', '-p', '-e', ';', 'display', '-p', '#{cursor_x} #{cursor_y}')
            if now == was:
                break
        *text, at = now.rstrip('\n').split('\n')
        return tuple(text[:rows]), tuple(map(int, at.split()))

    def wait(seconds):
        end = time.monotonic() + seconds
        while film is not None and time.monotonic() < end:
            screen = look()
            if not film or film[-1][1] != screen:
                film.append((time.monotonic(), screen))
            time.sleep(0.04)
        time.sleep(max(0, end - time.monotonic()))

    try:
        wait(0.8)
        for step in steps:
            if step.startswith('~'):
                wait(int(step[1:]) / 1000)
            elif step.startswith('+'):
                film, title = [], step[1:]
            elif step.startswith('@'):
                wait(0.25)
                text, at = look()
                with open(f'{out}/{step[1:]}.txt', 'w') as f:
                    f.write(re.sub(r'\x1b\[[0-9;:?]*[A-Za-z]', '', '\n'.join(text)) + '\n')
                if bgmap:
                    names = {}
                    rows_ = [''.join(names.setdefault(st['bg'], chr(97 + len(names))) for _, st in row)
                             for row in grid(text, cols)]
                    with open(f'{out}/{step[1:]}.bg.txt', 'w') as f:
                        f.write('\n'.join(rows_) + '\n' + ' '.join(f'{v}={k}' for k, v in names.items()) + '\n')
                shots.append((step[1:], (text, at)))
            else:
                for tok in re.findall(r'<[^<>]+>|[^<]+|<', step):
                    name = tok[1:-1] if tok.startswith('<') and tok.endswith('>') and len(tok) > 2 else None
                    if name and (name in KEYS or re.fullmatch(r'[CM]-.', name)):
                        tmux('send-keys', KEYS.get(name, name))
                        wait(0.06 if film is None else 0.2)
                        continue
                    for part in [tok] if film is None else tok:
                        tmux('send-keys', '-l', '--', part)
                        wait(0.06 if film is None else pace.uniform(0.06, 0.16))
                wait(0.2)
        end, alive = time.monotonic(), tmux('list-sessions')
    finally:
        tmux('kill-server')
    if png and (shots or film):
        from playwright.sync_api import sync_playwright
        with sync_playwright() as p:
            b = p.chromium.launch(executable_path=shutil.which('chromium'))
            pg = b.new_page(viewport={'width': 1200, 'height': 900}, device_scale_factor=scale)

            def draw(screen):
                path = f'{out}/screen.html'
                with open(path, 'w') as f:
                    f.write(page(screen[0], cols, screen[1]))
                pg.goto('file://' + path)
                pg.evaluate('document.fonts.ready')
                os.remove(path)
                return pg.locator('#t').screenshot()

            for name, screen in shots:
                with open(f'{out}/{name}.png', 'wb') as f:
                    f.write(draw(screen))
            if film:
                gif(f'{out}/{title}.gif', film, end, draw)
            b.close()
    print('ended' if not alive.strip() else 'running', ' '.join(n for n, _ in shots), title or '')


if __name__ == '__main__':
    main()
