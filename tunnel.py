#!/usr/bin/env python3
"""The way to the Lighthouse. Its ssh door is behind a web server, so ssh runs this as its ProxyCommand
and the ssh bytes ride inside one HTTPS connection, which this game's own key opens.

  tunnel.py <lighthouse address>   join ssh (standard input and output) to the Lighthouse
  tunnel.py key                    send this computer's public ssh key, and teach ssh the way

Standard library only, Python 3.9 and later.
"""

import json
import os
import re
import select
import socket
import ssl
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import NoReturn
from urllib.parse import urlsplit

IDLE = 300  # seconds of silence before giving up; ssh speaks every 30
MARK = "# Vimsy: the Lighthouse. ssh rides there inside HTTPS, which the game's own key opens."
# What of a server's answer may go into ~/.ssh/config, where a stray letter could run a command.
USER, WAY = re.compile(r"[a-z][a-z0-9]{0,15}"), re.compile(r"https?://[A-Za-z0-9._:/-]+")
BUNDLES = ("/etc/ssl/cert.pem", "/etc/ssl/certs/ca-certificates.crt", "/etc/pki/tls/certs/ca-bundle.crt")


def plain(text):
    """What a server sent, without the letters that move the cursor or change colours."""
    return "".join(c for c in str(text).replace("\t", "    ") if c.isprintable() or c == "\n")


def stop(why) -> NoReturn:
    sys.stderr.write(plain(why).rstrip() + "\n")
    sys.exit(1)


def config():
    here = Path(__file__).resolve().parent
    homes = [os.environ.get("VIMSY_HOME"), here.parent, Path.home() / ".vimsy"]
    for home in homes:
        for name in ("lighthouse.json", "config.json"):  # the player's own Lighthouse comes before the game's server
            file = Path(home or "/nowhere") / name
            if file.exists():
                conf = json.loads(file.read_text())
                if conf.get("server") and conf.get("token"):
                    return {**conf, "home": home}
    stop("This game has no Lighthouse yet.")


def trust(system):
    """Who vouches for a web address: Python's own list or, where that is empty (python.org's Python on a Mac),
    the system's."""
    context = ssl.create_default_context()
    if system:
        for bundle in BUNDLES:
            if os.path.exists(bundle):
                context.load_verify_locations(bundle)
                break
    return context


def twice(work):
    try:
        return work(trust(False))
    except ssl.SSLCertVerificationError:
        return work(trust(True))
    except urllib.error.URLError as e:
        if not isinstance(e.reason, ssl.SSLCertVerificationError):
            raise
        return work(trust(True))


def open_door(url, token):
    """A connection that has become ssh's, and whatever the Lighthouse said right behind its yes."""
    u = urlsplit(url)
    if u.scheme not in ("http", "https") or not u.hostname:
        stop("Not a Lighthouse address: " + url)

    def connect(context):
        sock = socket.create_connection((u.hostname, u.port or (443 if u.scheme == "https" else 80)), timeout=20)
        return context.wrap_socket(sock, server_hostname=u.hostname) if u.scheme == "https" else sock

    try:
        sock = twice(connect)
    except OSError as e:
        stop("The Lighthouse cannot be reached: %s. Are you online?" % e)
    ask = "GET %s/ssh HTTP/1.1\r\nHost: %s\r\nConnection: Upgrade\r\nUpgrade: ssh\r\nAuthorization: Bearer %s\r\n\r\n"
    sock.sendall((ask % (u.path.rstrip("/"), u.netloc, token)).encode())
    data = b""
    while b"\r\n\r\n" not in data:
        more = sock.recv(4096)
        if not more or len(data) > 65536:
            stop("The Lighthouse did not answer.")
        data += more
    head, _, rest = data.partition(b"\r\n\r\n")
    lines = head.decode("latin-1").split("\r\n")
    status = lines[0].split(" ")[1] if lines[0].count(" ") else ""
    if status != "101":
        size = [int(line.split(":")[1]) for line in lines[1:] if line.lower().startswith("content-length:")]
        while size and len(rest) < min(size[0], 4096):
            more = sock.recv(4096)
            if not more:
                break
            rest += more
        said = rest.decode("utf-8", "replace").strip()
        stop(said if said and "<" not in said else "The Lighthouse is dark right now (%s). Try again later." % status)
    return sock, rest


def write(fd, data):
    while data:
        data = data[os.write(fd, data) :]


def tunnel(url):
    sock, rest = open_door(url, config()["token"])
    write(1, rest)
    sock.settimeout(60)
    waiting = getattr(sock, "pending", lambda: 0)  # what TLS has already read and not yet handed over
    try:
        while True:
            ready = [sock] if waiting() else select.select([sock, 0], [], [], IDLE)[0]
            if not ready:
                break
            if sock in ready:
                data = sock.recv(65536)
                if not data:
                    break
                write(1, data)
            if 0 in ready:
                data = os.read(0, 65536)
                if not data:
                    break
                sock.sendall(data)
    except (OSError, ValueError):
        pass
    try:
        sock.close()
    except OSError:
        pass


def send(url, body, token):
    ask = urllib.request.Request(url, json.dumps(body).encode(), {"Content-Type": "application/json", "Authorization": "Bearer " + token})
    try:
        with twice(lambda context: urllib.request.urlopen(ask, timeout=20, context=context)) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        try:
            said = json.loads(e.read()).get("error")
        except ValueError:
            said = ""
        stop(said or "The game's server said no (%s)." % e.code)
    except (OSError, ValueError) as e:
        stop("The game's server cannot be reached: %s. Are you online?" % getattr(e, "reason", e))


def key():
    conf = config()
    folder = Path.home() / ".ssh"
    public = folder / "id_ed25519.pub"
    if not public.exists():
        stop("No key here yet. Make one first:  ssh-keygen -t ed25519")
    ssh = send(conf["server"].rstrip("/") + "/api/v1/key", {"key": public.read_text().strip()}, conf["token"]).get("ssh")
    if not ssh:
        stop("Your key is sent, but this game's server has no Lighthouse to sail to.")
    user, way = str(ssh.get("user")), str(ssh.get("url"))
    if not USER.fullmatch(user) or not WAY.fullmatch(way):
        stop("The answer of this game's server makes no sense, so I wrote nothing down.")
    file = folder / "config"
    lines = file.read_text().split("\n") if file.exists() else []
    block = [
        MARK,
        "Host lighthouse",
        "  User " + user,
        '  ProxyCommand python3 "%s" %s' % (Path(__file__).resolve(), way),
        "  IdentityFile ~/.ssh/id_ed25519",
        "  IdentitiesOnly yes",
        "  ServerAliveInterval 30",
    ]
    print("Your public key is with the Lighthouse now.")
    if MARK in lines:  # ours from before: the way may have changed
        start = end = lines.index(MARK)
        if lines[end + 1 : end + 2] == ["Host lighthouse"]:
            end += 1
        while lines[end + 1 : end + 2] and lines[end + 1][:1] in (" ", "\t"):
            end += 1
        lines[start : end + 1] = block
    elif any(line.split()[:1] == ["Host"] and "lighthouse" in line.split()[1:] for line in lines):
        block = []
        print("~/.ssh/config already has a Host lighthouse of your own, so I left it alone.")
    else:
        while lines and not lines[-1].strip():
            lines.pop()
        lines += ([""] if lines else []) + block + [""]
        print("ssh knows the way too: I wrote it down in ~/.ssh/config. Have a look.")
    if block:
        tmp = folder / "config.vimsy"
        with os.fdopen(os.open(str(tmp), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
            f.write("\n".join(lines))
        os.replace(str(tmp), str(file))
    print("Over there you are %s. Next:  ssh lighthouse" % user)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        stop(__doc__)
    key() if sys.argv[1] == "key" else tunnel(sys.argv[1])
