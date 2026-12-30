"""A stranger's way: the public line, on the scoreboard and off it, an update, a Lighthouse of their own.
The real installer, launcher and game against servers on loopback. Run: python3 tests/test_board.py"""
import http.server
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import threading
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "server"))
import server as S  # noqa: E402

# What a session does is typed as keys, which Neovim only reads between callbacks: so it is a coroutine that sleeps.
LUA = """
local api, ui, U = vim.api, require('vimsy.ui'), require('vimsy.util')
local Sv, W, net = require('vimsy.save'), require('vimsy.world'), require('vimsy.net')
local co
local function sleep(ms)
  vim.defer_fn(function() coroutine.resume(co) end, ms)
  coroutine.yield()
end
local function text()
  for i = #ui.owners, 1, -1 do
    if api.nvim_win_is_valid(ui.owners[i]) then
      return table.concat(api.nvim_buf_get_lines(api.nvim_win_get_buf(ui.owners[i]), 0, -1, false), '\\n')
    end
  end
  return ''
end
local function till(what, f)
  for _ = 1, 200 do
    if f() then return end
    sleep(25)
  end
  error('waited for ' .. what .. '\\n' .. text())
end
local function see(s) till(s, function() return text():find(s, 1, true) end) end
local function press(...)
  for _, k in ipairs({ ... }) do
    api.nvim_input(k)
    sleep(60)
  end
end
co = coroutine.create(function()
  local ok, err = pcall(function()
    till('the map', function() return W.room and #ui.owners == 1 end)
    %s
  end)
  io.stdout:write(ok and 'PLAYED\\n' or 'FAILED ' .. tostring(err) .. '\\n')
  vim.cmd(ok and 'qall!' or 'cquit')
end)
coroutine.resume(co)
"""


def serve(app: S.App) -> str:
    server = S.serve(app, "127.0.0.1", 0)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return "http://127.0.0.1:%s" % server.server_address[1]


def newer(tar: bytes, build: str) -> bytes:
    """The same game as another build."""
    out = io.BytesIO()
    with tarfile.open(fileobj=io.BytesIO(tar)) as old, tarfile.open(fileobj=out, mode="w:gz") as new:
        for m in old:
            data = f"{build}\n".encode() if m.name == "BUILD" else old.extractfile(m).read()
            m.size = len(data)
            new.addfile(m, io.BytesIO(data))
    return out.getvalue()


class Lamp(http.server.BaseHTTPRequestHandler):
    """As much of a Lighthouse as the game asks for before anybody goes there."""

    shown = "SHA256:lamp"

    def do_GET(self):
        body = json.dumps({"fingerprint": self.shown}).encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *a): pass


def main() -> None:
    tmp = Path(tempfile.mkdtemp())
    home, seen = tmp / "home", []
    (tmp / "disk").mkdir()
    home.symlink_to("disk")  # as /home is on some computers, and a Mac's folder for temporary files
    vimsy, conf = home / ".vimsy", home / ".vimsy/config.json"
    S.Handler.log_request = lambda self, *a: seen.append((self.command, self.path, bool(self.bearer())))
    app = S.App(tmp / "central")
    app.sync(app.owner, {"name": "Ada", "xp": 900, "done": {ch: 3 for ch in app.known["done"]}})
    url = serve(app)
    env = {"HOME": str(home), "PATH": os.environ["PATH"], "SHELL": "/bin/bash", "TERM": "xterm-256color", "LANG": "C.UTF-8",
           "VIMSY_TEST": "1", "VIMSY_NO_START": "1", "VIMSY_SKIP_TITLE": "1"}

    def run(line: str) -> subprocess.CompletedProcess:
        return subprocess.run(["sh", "-c", line], env=env, capture_output=True, text=True, timeout=300)

    def play(body: str) -> list:
        """What the game asked the servers for meanwhile."""
        seen.clear()
        (tmp / "play.lua").write_text(LUA % body)
        got = run(f"'{home}/.local/bin/vimsy' --headless -c 'luafile {tmp}/play.lua'")
        assert got.returncode == 0 and "PLAYED" in got.stdout, body + got.stdout + got.stderr
        return list(seen)

    def config() -> dict:
        assert conf.stat().st_mode & 0o777 == 0o600
        return json.loads(conf.read_text())

    def others() -> list[dict]:
        return [p for p in app.players.values() if p is not app.owner]

    try:
        # The game brings its own Neovim; this computer's will do when it is the same one.
        mine = shutil.which("nvim")
        pinned = re.search(r"^NVIM=(\S+)$", app.script, re.M)[1]
        if mine and f"NVIM {pinned}\n" in run(f"'{mine}' --version").stdout:
            (vimsy / "nvim/bin").mkdir(parents=True)
            (vimsy / "nvim/bin/nvim").symlink_to(mine)

        got = run(f"curl -fsSL {url}/i | sh")
        assert got.returncode == 0 and "Vimsy is ready" in got.stdout, got.stdout + got.stderr
        assert config() == {"server": url} and not others()

        # A visitor: the game asks for its newest version and the board, and tells nothing of the player.
        env["VIMSY_WARP"] = "river.end"
        asked = play("press('<Space>', 's') see('put me on it') see('1  Ada') see('you would be number 2.') press('i') see('Everyone sees it') press('<Esc>') see('put me on it')")
        assert asked == [("GET", "/api/v1/version", False), ("GET", "/api/v1/board", False)] and not others(), asked
        assert config() == {"server": url}
        del env["VIMSY_WARP"]

        # On it, with the name they want there. Nothing more than that.
        play("press('<Space>', 's') see('put me on it') press('i') see('Dev_') press('<BS><BS><BS>', 'Robin', '<CR>') see('You are number 2.') see('2  Robin') see('  Robin   Lv')")
        (robin,) = others()
        assert config() == {"server": url, "token": robin["token"], "joined": True}
        assert robin["state"]["name"] == "Robin" and robin["public"] and not robin["invited"] and not robin["lighthouse"], robin

        # The next day they are still on it, find their page, and leave: the server forgets them.
        asked = play("press('<Space>', 's') see('take me off') press('o') see('/me#key=' .. net.conf().token) press('<CR>') see('take me off') press('x') see('put me on it')")
        assert ("POST", "/api/v1/sync", True) in asked and not others() and config() == {"server": url}

        # Whatever a player types arrives as it was.
        play(r"""local r net.api('POST', '/api/v1/join', { label = '"é" \\\\n %s \\"\nend' }, function(x) r = x end) till('an answer', function() return r end)""")
        assert [p["label"] for p in others()] == [r'"é" \\n %s \"end'], others()
        app.drop(others()[0])

        # The line of a player the keeper made: friends alone see them until they say so, and leaving forgets nobody.
        friend = app.players[app.invite({"name": "Robin"})["id"]]
        assert run(f"curl -fsSL {url}/i | sh -s -- {friend['token']}").returncode == 0
        assert config() == {"server": url, "token": friend["token"]}
        play("press('<Space>', 's') see('Only friends see you.') press('i') see('Robin_') press('<CR>') see('take me off')")
        assert friend["public"] and others() == [friend]
        play("press('<Space>', 's') see('take me off') press('x') see('Only friends see you.')")
        assert not friend["public"] and config()["token"] == friend["token"]

        # Their key stops working: the game says so and keeps it, and they can go on as a new player.
        app.change(friend["id"], {"remove": True})
        play("press('<Space>', 's') see('no longer works') see('1  Ada')")
        assert config() == {"server": url, "token": friend["token"]} and not others()
        play("press('<Space>', 's') see('no longer works') press('i') see('Robin_') press('<CR>') see('take me off') press('x') see('put me on it')")
        assert config() == {"server": url} and not others()

        # A newer game arrives while they play and is there the next time; or at once, from the menu.
        was = (vimsy / "game/BUILD").read_text().strip()
        assert was == app.build
        play("press('<Space>', 'u') till('no news', function() return (ui.last_toast or ''):find('up to date', 1, true) end)")
        app.build, app.tar = "9.9.1+next", newer(app.tar, "9.9.1+next")
        play("till('the download', function() return U.read(U.home .. '/game.new/BUILD') end)")
        assert (vimsy / "game/BUILD").read_text().strip() == was
        play("assert(net.version() == '9.9.1+next')")
        app.build, app.tar = "9.9.2+again", newer(app.tar, "9.9.2+again")
        play("if net.version() == '9.9.2+again' then return end press('<Space>', 'u') see('A newer Vimsy is here.') press('r') sleep(9000)")
        assert (vimsy / "game/BUILD").read_text().strip() == app.build
        conf.write_text('{"server": "http://127.0.0.1:9"}')
        play("press('<Space>', 'u') see('Are you online?') press('<CR>', '<CR>') press('<Space>', 's') see('out of reach')")
        conf.write_text(json.dumps({"server": url}))

        # A Lighthouse of their own, by the line on that server's page: only that server hears of the player.
        lamp = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Lamp)
        threading.Thread(target=lamp.serve_forever, daemon=True).start()
        mine = S.App(tmp / "mine", box="http://127.0.0.1:%s" % lamp.server_address[1])
        here = serve(mine)
        mine.invite({"name": "Robin", "lighthouse": True})
        line = f"'{home}/.local/bin'/" + next(p["link"] for p in mine.everyone(here)["players"] if p["label"])
        link = vimsy / "lighthouse.json"
        assert run(f"{line}x").returncode == 1 and run(f"{line}\\'").returncode == 2 and run(line.rsplit(" ", 1)[0]).returncode == 2
        assert not link.exists()
        got = run(line)
        assert got.returncode == 0 and link.stat().st_mode & 0o777 == 0o600, got
        good = mine.box, Lamp.shown  # they end up in commands and on the screen, so nothing odd is taken
        for mine.box, Lamp.shown in ((f"{good[0]}/'", good[1]), (good[0], good[1] + "\x1b[2J")):
            assert ("POST", "/api/v1/sync", True) in play("sleep(800) assert(not Sv.S.box and not Sv.S.flags.lighthouse)")
        mine.box, Lamp.shown = good
        asked = play("till('the lamp', function() return Sv.S.flags.lighthouse end) assert(Sv.S.box.user == 'robin' and Sv.S.box.fingerprint == 'SHA256:lamp')")
        assert sorted(set(asked)) == [("GET", "/api/v1/version", False), ("POST", "/api/v1/sync", True)] and not others(), asked
        said = run(f"cd '{vimsy}/game' && python3 -c 'import tunnel; print(tunnel.config()[\"server\"])'")
        assert said.stdout.strip() == here, said
        link.unlink()
        play("till('the dark', function() return not Sv.S.flags.lighthouse and not Sv.S.box end)")
        print("ok   board")
    finally:
        shutil.rmtree(tmp)


if __name__ == "__main__":
    main()
