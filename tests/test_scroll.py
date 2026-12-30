"""Neovim must redraw our windows, never have the terminal scroll a part of a row: WezTerm's
stable release moves the text beside it too. Run: python3 tests/test_scroll.py"""
import fcntl
import os
import pty
import select
import struct
import subprocess
import tempfile
import termios
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OPEN = "lua vim.defer_fn(function() require('vimsy.play').start('%s') end, 500)"


def play(level, zone, keys):
    """What the game writes to a terminal that can scroll part of a row while `keys` are typed."""
    home = tempfile.mkdtemp()
    pid, fd = pty.fork()
    if pid == 0:
        env = {**os.environ, "HOME": home, "VIMSY_HOME": home + "/.vimsy", "VIMSY_TEST": "1", "VIMSY_WARP": zone,
               "TERM": "xterm-256color"}
        os.execvpe("nvim", ["nvim", "--clean", "-u", ROOT + "/init.lua", "-c", OPEN % level], env)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 38, 107, 0, 0))
    out = b""

    def read(seconds):
        nonlocal out
        end = time.time() + seconds
        while time.time() < end:
            if select.select([fd], [], [], 0.05)[0]:
                new = os.read(fd, 65536)
                out += new
                if b"\x1b[?69$p" in new:
                    os.write(fd, b"\x1b[?69;2$y")

    read(2.5)
    for key in keys:
        os.write(fd, key.encode())
        read(0.25)
    # Killed, it would write its save while the folder is being removed.
    os.write(fd, b"\x1b:qa!\r")
    try:
        while os.read(fd, 65536):
            pass
    except OSError:  # how Linux says that the other end is closed
        pass
    os.waitpid(pid, 0)
    subprocess.run(["rm", "-rf", home], check=True)
    return out


def main():
    typed = ['i', 'print("Steady")\r', 'print("Go!")\r', "\x1b", "k", "dd", "u", "dd", "p", "O", "\x1b", "gg", "dG", "u"]
    out = play("river.lines", "river.den", typed)
    assert b"\x1b[?69$p" in out, "Neovim no longer asks whether the terminal can: this test proves nothing"
    assert b"Steady" in out, out[-2000:]
    assert b"\x1b[?69h" not in out, "the terminal was told to scroll part of a row"
    print("ok   scroll")


if __name__ == "__main__":
    main()
