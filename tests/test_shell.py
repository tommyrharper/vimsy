"""The practice shell's helpers: the guard on rm and mv, hint and answer. Run: python3 tests/test_shell.py"""
import os
import subprocess
import tempfile

RC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "shell", "rc.bash")


def main():
    top = os.path.realpath(tempfile.mkdtemp())
    box, out, ctl = (os.path.join(top, d) for d in ("box", "out", "ctl"))

    def sh(script, cwd=box, own=""):
        env = {"PATH": os.environ["PATH"], "HOME": box, "VIMSY_BOX": box, "VIMSY_CTL": ctl, "VIMSY_NAME": "robin", "VIMSY_OWN": own}
        p = subprocess.run(["bash", "--noprofile", "--norc", "-c", f'. "{RC}"; {script}'], cwd=cwd, env=env,
                           capture_output=True, text=True, timeout=20)
        return p.returncode, p.stdout + p.stderr

    def fresh():
        subprocess.run(["rm", "-rf", box, out, ctl], check=True)
        for d in (os.path.join(box, "sub"), out, ctl):
            os.makedirs(d)
        for f in (os.path.join(box, "a.txt"), os.path.join(box, "sub", "b.txt"), os.path.join(out, "keep.txt")):
            open(f, "w").write("x\n")

    def there(*parts):
        return os.path.exists(os.path.join(top, *parts))

    fresh()
    assert sh("rm a.txt")[0] == 0 and not there("box", "a.txt")
    for line in (f"rm {out}/keep.txt", "rm ../out/keep.txt", "rm -rf ..", "rm -rf /", "mv sub/b.txt ../out/", f"mv -t {out} sub/b.txt",
                 "rm -r .", "rm -rf ~", f"rmdir {box}"):
        fresh()
        code, said = sh(line)
        assert code != 0 and "island" in said, (line, code, said)
        assert there("out", "keep.txt") and there("box", "sub", "b.txt") and there("box", "a.txt"), line
    # Outside the island nothing is deleted, even by a bare name.
    code, said = sh("rm keep.txt", cwd=out)
    assert code != 0 and there("out", "keep.txt"), said
    # Up and home are fine while they stay inside.
    for line in ("mv b.txt ..", "mv b.txt ~", "mv b.txt ~/", f"mv b.txt {box}"):
        fresh()
        assert sh(line, cwd=os.path.join(box, "sub"))[0] == 0 and there("box", "b.txt"), line
    fresh()
    assert sh("rm -r sub && mv a.txt c.txt")[0] == 0 and there("box", "c.txt") and not there("box", "sub")
    # A mission with `own`: the folder it opens in is the one that may be touched.
    fresh()
    code, said = sh(f"rm {box}/a.txt", cwd=out, own=out)
    assert code != 0 and "this folder" in said and there("box", "a.txt"), said
    assert sh("rm -r .", cwd=out, own=out)[0] != 0 and there("out", "keep.txt")
    assert sh("rm keep.txt", cwd=out, own=out)[0] == 0 and not there("out", "keep.txt")

    # hint and answer still work with a broken PATH, and a long hint is folded.
    long = "word " * 30
    open(os.path.join(ctl, "hints"), "w").write(f"first\n{long.strip()}\n")
    code, said = sh("PATH=/nowhere; hint; hint; hint")
    lines = [line for line in said.replace("\x1b[38;5;222m", "").replace("\x1b[0m", "").splitlines() if line]
    assert code == 0 and lines[0] == "first" and all(len(line) <= 76 for line in lines) and len(lines) > 4, said
    key = subprocess.run("printf '%s' beacon | cksum", shell=True, capture_output=True, text=True).stdout
    open(os.path.join(ctl, "expect"), "w").write(key)
    assert "Yes" in sh("PATH=/nowhere; answer Beacon")[1] and "Not quite" in sh("answer foghorn")[1]
    assert open(os.path.join(ctl, "answers")).read() == "beacon\n"
    # Inside the game `vimsy` only checks a module.
    code, said = sh("vimsy")
    assert code == 0 and "vimsy check <folder>" in said, said
    root = os.path.dirname(os.path.dirname(RC))
    code, said = sh(f'VIMSY_ROOT="{root}"; vimsy check "{root}/tests/modules/reef"')
    assert code == 0 and "CHECK OK" in said, said
    subprocess.run(["rm", "-rf", top], check=True)
    print("ok   shell")


if __name__ == "__main__":
    main()
