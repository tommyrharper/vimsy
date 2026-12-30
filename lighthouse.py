#!/usr/bin/env python3
"""lighthouse build    makes an Android app of your last commit, for your phone
lighthouse agent    sends your last commit to an AI agent, which does what BRIEF.md asks
lighthouse watch    shows what the agent is doing
lighthouse fetch    brings its work home, as the branch agent
Run them inside the app's git repository."""

# Standard library only, Python 3.9 and later. The connection and the game's settings are tunnel.py's.

import io
import json
import os
import re
import subprocess
import sys
import tarfile
import textwrap
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

from tunnel import config, plain, stop, twice

BODY = 5 * 2**20  # what the gate takes


def git(*args, folder=".", feed=b"", **env):
    """What git answers, or None when it says no."""
    try:
        done = subprocess.run(["git", "-C", str(folder), *args], input=feed, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                              env={**os.environ, **env})  # fmt: skip
    except FileNotFoundError:
        stop("There is no git on this computer yet.")
    return done.stdout if done.returncode == 0 else None


def line(said):
    return (said or b"").decode("utf-8", "surrogateescape").rstrip("\n")


def door():
    """The Lighthouse's address, which the game wrote down when it first saw its light, and the player's key to it."""
    conf = config()
    try:
        url = json.loads((Path(conf["home"]) / "state.json").read_text(encoding="utf-8"))["box"]["url"]
    except (OSError, ValueError, KeyError, TypeError):
        stop("This game has no Lighthouse yet.")
    return url.rstrip("/"), conf["token"]


def ask(path, body=None, **headers):
    """What the Lighthouse answers, and its headers."""
    url, token = door()
    named = {k.replace("_", "-"): v for k, v in headers.items()}
    request = urllib.request.Request(url + path, body, {"Authorization": "Bearer " + token, **named})
    try:
        with twice(lambda context: urllib.request.urlopen(request, timeout=420, context=context)) as r:
            return r.read(), r.headers
    except urllib.error.HTTPError as e:
        said = e.read(4096).decode("utf-8", "replace").strip()
        stop(said if said and "<" not in said else "The Lighthouse is dark right now (%s). Try again later." % e.code)
    except OSError as e:
        stop("The Lighthouse cannot be reached: %s. Are you online?" % getattr(e, "reason", e))


def repository():
    top = line(git("rev-parse", "--show-toplevel"))
    if not top:
        stop("This folder is not in a git repository. Go to your app's folder first, with cd.")
    return top


def notes(top):
    folder = Path(line(git("rev-parse", "--absolute-git-dir", folder=top))) / "lighthouse"
    folder.mkdir(exist_ok=True)
    return folder


def tarball(top):
    """The last commit's files as git keeps them. `git archive` leaves some out and changes the line ends of others."""
    entries = []
    for entry in (git("ls-tree", "-r", "-z", "HEAD", folder=top) or b"").split(b"\0")[:-1]:
        about, name = entry.split(b"\t", 1)
        mode, _, blob = about.split()
        name = name.decode("utf-8", "surrogateescape")
        if mode == b"120000":
            stop("%s is a link to another file, and the Lighthouse takes only plain files. Remove it, commit, then try again." % name)
        if mode == b"160000":
            stop("%s is a git repository of its own, and the Lighthouse takes only plain files. Remove it, commit, then try again." % name)
        entries.append((name, 0o755 if mode == b"100755" else 0o644, blob))
    blobs = io.BytesIO(git("cat-file", "--batch", folder=top, feed=b"".join(blob + b"\n" for _, _, blob in entries)) or b"")
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode="w:gz") as tar:
        for name, mode, _ in entries:
            head = blobs.readline().split()
            if len(head) != 3:
                stop("git could not pack your last commit.")
            member = tarfile.TarInfo(name)
            member.mode, member.size = mode, int(head[2])
            tar.addfile(member, blobs)
            blobs.read(1)
    return out.getvalue()


def packed(top, why, brief=False):
    """The app's name and the source of its last commit, when that can be sent."""
    if git("rev-parse", "--verify", "HEAD", folder=top) is None:
        stop("There is no commit here yet. Commit first: %s." % why)
    if git("status", "--porcelain", "--untracked-files=no", folder=top) != b"":
        stop("Commit first: %s." % why)
    if git("cat-file", "-e", "HEAD:AndroidManifest.xml", folder=top) is None:
        stop("There is no AndroidManifest.xml at the top of your last commit, so this is not an Android app yet.")
    if brief and git("cat-file", "-e", "HEAD:BRIEF.md", folder=top) is None:
        stop("There is no BRIEF.md in your last commit. Write down there what you want, commit it, then try again.")
    door()
    app = re.sub("[^a-z0-9-]", "-", Path(top).name.lower()).lstrip("-")[:40] or "app"
    source = tarball(top)
    if len(source) > BODY:
        stop("Your app is too large: %d MB at most, packed." % (BODY >> 20))
    print("Sending your last commit to the Lighthouse...", flush=True)
    return app, source


def build():
    top = repository()
    app, source = packed(top, "the Lighthouse builds your last commit")
    print("The builder takes one app at a time, so this may take a few minutes.", flush=True)
    made = json.loads(ask("/build", source, Content_Type="application/gzip", X_App=app)[0])
    print(plain(made["log"]).rstrip("\n"))
    if not made["ok"]:
        stop("The build failed: read the first error above.")
    for name in ("url", "word", "build"):
        (notes(top) / name).write_text("%s\n" % plain(made[name]))
    print("\nBuilt %s, build %s.\n" % (app, plain(made["build"])))
    code = re.findall(r"\x1b\[[0-9;]*m|[^\x00-\x1f\x7f-\x9f]|\n", made["qr"])  # its colours, and nothing else that steers a terminal
    print("".join(code) + plain(made["url"]))
    print("On your phone: scan the code, tap Install.")


def agent():
    top = repository()
    app, source = packed(top, "the agent starts from your last commit", brief=True)
    commit = line(git("rev-parse", "HEAD", folder=top))
    ask("/agent", source, Content_Type="application/gzip", X_App=app, X_Commit=commit)
    (notes(top) / "run").write_text(commit + "\n")
    print("The agent has your brief and is at work on %s. It may take half an hour." % app)
    print("See what it does:  lighthouse watch")


def watch():
    seen = 0
    try:
        while True:
            run = json.loads(ask("/run?from=%d" % seen)[0])
            for said in run["lines"]:
                print("  " + plain(said), flush=True)
            seen = run["next"]
            if run["state"] != "running":
                break
            time.sleep(3)
    except KeyboardInterrupt:
        print("\nThe agent works on. Look again with:  lighthouse watch")
        return
    if run["state"] == "failed":
        stop("\nThe agent did not finish. %s\nTo see how far it came:  lighthouse fetch" % run["reason"])
    print("\nThe agent is done with %s. It says:\n\n%s\n" % (plain(run["app"]), plain(run["summary"])))
    print("Bring its work home:  lighthouse fetch")


def main_branch(top):
    names = [n for n in line(git("for-each-ref", "--format=%(refname:short)", "refs/heads", folder=top)).split("\n") if n != "agent"]
    return next((n for n in ("main", "master") if n in names), names[0] if names else "main")


def fetch():
    top = repository()
    main = main_branch(top)
    if line(git("symbolic-ref", "-q", "HEAD", folder=top)) == "refs/heads/agent":
        stop("You are on the branch agent, and its work goes there. First:  git switch %s" % main)
    data, about = ask("/run/tree")
    sent, app, when = (plain(about.get(name, "")) for name in ("X-Commit", "X-App", "X-Finished"))
    words = plain(urllib.parse.unquote(about.get("X-Summary", "")))
    if not re.fullmatch("[0-9a-f]{40}", sent) or not re.fullmatch("[0-9]{1,12}", when):
        stop("The Lighthouse gave a strange answer. Try again later.")
    if git("cat-file", "-e", sent + "^{commit}", folder=top) is None:
        stop("The agent worked on %s, from commit %s, and this repository has no such commit. Go to that app's folder first, with cd."
             % (app, sent[:7]))  # fmt: skip
    index = notes(top) / "index"  # one of its own: what the player has staged stays as it is
    leftovers = (index, index.with_name("index.lock"))  # a fetch that was killed leaves them too
    for file in leftovers:
        file.unlink(missing_ok=True)
    entries = []
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        for member in tar:
            blob = git("hash-object", "-w", "--stdin", folder=top, feed=tar.extractfile(member).read())  # type: ignore[union-attr]
            if blob is None:
                stop("git could not keep the agent's files. Is the disk full?")
            mode = "100755" if member.mode & 0o100 else "100644"
            entries += ["--cacheinfo", "%s,%s,%s" % (mode, line(blob), member.name)]
    try:
        added = git("update-index", "--add", *entries, folder=top, GIT_INDEX_FILE=str(index))
        tree = git("write-tree", folder=top, GIT_INDEX_FILE=str(index)) if added is not None else None
    finally:
        for file in leftovers:
            file.unlink(missing_ok=True)
    if tree is None:
        stop("git does not trust a file name in the agent's work, so nothing was changed here. Tell the keeper.")
    done = about.get("X-State") == "done"
    title = textwrap.shorten(words.split("\n")[0], 64, placeholder="...") if done else "unfinished work"
    who = {"GIT_%s_%s" % (role, what): value for role in ("AUTHOR", "COMMITTER") for what, value in (
        ("NAME", "Lighthouse agent"), ("EMAIL", "agent@lighthouse.invalid"), ("DATE", "@%s +0000" % when))}  # fmt: skip
    commit = line(git("commit-tree", line(tree), "-p", sent, folder=top, feed=("Agent: %s\n\n%s\n" % (title, words)).encode(), **who))
    before = line(git("rev-parse", "-q", "--verify", "refs/heads/agent", folder=top))
    if not commit or git("branch", "-f", "agent", commit, folder=top) is None:
        stop("git could not make the branch agent. Is it open in another folder?")
    if not done:
        print("Careful: the agent did not finish. %s This is how far it came, and it may not even build.\n" % words)
    if before and before != commit:
        print("Your branch agent held commit %s before. To see that one again:  git show %s\n" % (before[:7], before[:7]))
    print("The agent's work on %s is here, on the branch agent. Your own files are as they were." % app)
    print("Which commits are new:   git log %s..agent --oneline" % main)
    print("Which files changed:     git diff %s agent --stat" % main)


COMMANDS = {"build": build, "agent": agent, "watch": watch, "fetch": fetch}


def main():
    for out in (sys.stdout, sys.stderr):
        out.reconfigure(encoding="utf-8", errors="replace")  # type: ignore[union-attr]
    command = COMMANDS.get(sys.argv[1]) if len(sys.argv) == 2 else None
    if not command:
        stop(__doc__)
    try:
        command()
    except KeyboardInterrupt:
        sys.exit(130)
    except json.JSONDecodeError:
        stop("The Lighthouse gave a strange answer. Try again later.")
    except Exception as e:
        stop("That went wrong: %s. Try again later." % (e or type(e).__name__))


if __name__ == "__main__":
    main()
