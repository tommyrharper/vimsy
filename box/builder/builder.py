"""The app builder. It turns a tiny Android source tree (AndroidManifest.xml, Java under src/, perhaps res/
and assets/) into a signed APK with Google's own tools and no Gradle. Nothing in the source is ever run:
aapt2, javac and d8 only read it. One build at a time, each in a directory of its own under /tmp."""

from __future__ import annotations

import base64
import hashlib
import http.client
import io
import json
import os
import re
import resource
import secrets
import shutil
import signal
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import traceback
import zipfile
import zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

KEYS = Path("/keys")  # a volume: a phone only takes an update signed with the key of the app it has
SDK = "/opt/android"
JAVA = "/opt/java/bin/"  # the Dockerfile gives every JVM started from here its heap limit
ANDROID = f"{SDK}/android.jar"
APKSIGNER = (JAVA + "java", "-jar", f"{SDK}/lib/apksigner.jar")
ENV = {"LANG": "C.UTF-8"}  # all that a tool gets to know
APP = re.compile(r"[a-z0-9][a-z0-9-]{0,39}")
VERSION = re.compile(r"[1-9][0-9]{0,8}")  # versionCode is a 32-bit number
RESOURCE = re.compile(r"\.|[a-z_][a-z0-9_]*(\.|$)")  # the Android Gradle plugin's rule; aapt2 skips a hidden file
BODY = 5 * 2**20
UNPACKED = 20 * 2**20
MEMBERS = 2000
STEP, TOTAL = 60, 120  # seconds for one tool, and for a whole build
LOG = 20000
FILE = 64 * 2**20  # the largest file anything here may write
MEMORY = 384 * 2**20  # the address space of a tool that is not a JVM: aapt2 unpacks a picture whole, whatever its size
CALLERS = 32  # served at once: even if each holds a full body, a build keeps the memory it needs
PIECE = 3 * 2**16  # of an APK on its way out; a multiple of 3, so that the base64 of the pieces is that of the whole

lock = threading.Lock()


class Stop(Exception):
    """The build ends here; the words are for the player."""


def unpack() -> None:
    """Run as a tool of its own, in the build's directory: writes the manifest, src/, res/ and assets/ found in
    out/source.tgz and nothing else. Whatever a hostile tarball does to this reader, the step's timeout ends it."""
    big = f"The app is larger than {UNPACKED >> 20} MB unpacked."
    room = UNPACKED + 4 * 2**20  # for the headers of 2000 members
    gz = zlib.decompressobj(31)  # gzip and nothing else
    try:
        raw = gz.decompress(Path("out/source.tgz").read_bytes(), room)
        if not gz.eof:
            sys.exit(big if len(raw) == room else "The source arrived cut short.")
        size = 0
        with tarfile.open(fileobj=io.BytesIO(raw), mode="r:") as tar:
            for count, member in enumerate(tar, 1):
                name, parts = member.name, member.name.split("/")
                if count > MEMBERS:
                    sys.exit(f"The app has more than {MEMBERS} files.")
                if name.startswith("/") or ".." in parts or len(name) > 200:
                    sys.exit(f"The file name {name[:200]!r} is not allowed.")
                if not (member.isfile() or member.isdir()):
                    sys.exit(f"{name} is a link or a special file. Only plain files and folders can be built.")
                if not 0 <= member.size <= UNPACKED - size:  # a sparse file is small in the tarball and large here
                    sys.exit(big)
                size += member.size
                parts = [part for part in parts if part not in ("", ".")]
                if not member.isfile() or parts != ["AndroidManifest.xml"] and (len(parts) < 2 or parts[0] not in ("src", "res", "assets")):
                    continue
                # aapt2 takes any file name, and then writes an R.java that javac cannot read
                if parts[0] == "res" and len(parts) == 3 and not parts[1].startswith("values") and not RESOURCE.match(parts[2]):
                    sys.exit(f"{'/'.join(parts)}: the name of a resource file may only have small letters, digits and _ "
                             "before its ending, and may not start with a digit.")
                path = Path(*parts)
                path.parent.mkdir(parents=True, exist_ok=True)
                with path.open("wb") as out:
                    shutil.copyfileobj(tar.extractfile(member) or io.BytesIO(), out)
    except (zlib.error, tarfile.TarError, OSError, ValueError):
        sys.exit("The source did not arrive as a gzip tarball that can be unpacked.")
    if not os.path.isfile("AndroidManifest.xml"):
        sys.exit("There is no AndroidManifest.xml at the top of the app.")
    if not any(path.is_file() for path in Path("src").rglob("*.java")):
        sys.exit("There is no .java file under src/.")


def keystore(app: str, run) -> tuple[str, str]:
    """The app's own signing key and its password, made on the first build and never replaced."""
    store, word, new = (KEYS / f"{app}.{end}" for end in ("p12", "pass", "new"))
    if not store.exists():
        new.unlink(missing_ok=True)  # one that keytool did not finish
        word.write_text(secrets.token_urlsafe(32))
        run("Making a signing key for this app (keytool)", JAVA + "keytool", "-genkeypair", "-alias", "app",
            "-keyalg", "RSA", "-keysize", "2048", "-validity", "10000", "-dname", f"CN={app}",
            "-storetype", "PKCS12", "-keystore", str(new), "-storepass:file", str(word))
        new.rename(store)
        for path in (store, word, KEYS):  # on disk before an APK signed with it leaves: it cannot be made again
            fd = os.open(path, os.O_RDONLY)
            os.fsync(fd)
            os.close(fd)
    return str(store), str(word)


def build(app: str, version: str, body: bytes) -> tuple[dict, io.BufferedReader | None]:
    """One build from start to finish, in a directory that is gone afterwards. The APK comes back as an open
    file, which outlives its directory: in memory, the large APKs of a crowd would take what a build needs."""
    tmp = tempfile.mkdtemp(dir="/tmp")
    end = time.monotonic() + TOTAL
    log: list[str] = []
    answer: dict = {"ok": False, "package": ""}
    apk = None

    def run(title: str, *cmd: str) -> str:
        """One tool, run from the top of the source so that its messages name files as the player knows them.
        What it prints goes to a file, and only the end of that is read: a tool may print without end."""
        log.append(title and title + "\n")
        if not cmd[0].startswith(JAVA):  # a JVM has its heap limit instead
            cmd = ("/usr/bin/prlimit", f"--as={MEMORY}", *cmd)
        with open(f"{tmp}/out/log", "wb") as out:
            try:
                code = subprocess.run(cmd, cwd=tmp, env=ENV, stdin=subprocess.DEVNULL, stdout=out, stderr=out,
                                      timeout=max(0.01, min(STEP, end - time.monotonic()))).returncode
            except subprocess.TimeoutExpired:
                code = None
        with open(f"{tmp}/out/log", "rb") as out:
            out.seek(max(0, os.path.getsize(out.name) - 4 * LOG))
            said = out.read().decode(errors="replace").replace(tmp + "/", "")
        if code == 0 and not title:
            return said
        log.append(said if said.endswith("\n") or not said else said + "\n")
        if code is None:
            raise Stop("This step took too long, so the build was stopped.")
        if code:
            raise Stop(f"This step failed (code {code}), so the build stopped.")
        return said

    try:
        os.mkdir(f"{tmp}/out")
        Path(tmp, "out/source.tgz").write_bytes(body)
        run("Unpacking the source", sys.executable, "-I", __file__, "unpack")
        res = ["out/res.zip"] if os.path.isdir(f"{tmp}/res") else []
        if res:
            run("Preparing the resources (aapt2 compile)", f"{SDK}/aapt2", "compile", "--dir", "res", "-o", *res)
        assets = ["-A", "assets"] if os.path.isdir(f"{tmp}/assets") else []
        # --replace-version: the version asked for wins over one written in the manifest
        run("Packing the manifest and the resources (aapt2 link)", f"{SDK}/aapt2", "link", "-o", "out/app.zip",
            "-I", ANDROID, "--manifest", "AndroidManifest.xml", "--java", "out/gen", "--min-sdk-version", "26",
            "--target-sdk-version", "35", "--version-code", version, "--version-name", version, "--replace-version",
            *assets, *res)
        answer["package"] = run("", f"{SDK}/aapt2", "dump", "packagename", "out/app.zip").strip()
        # every path starts with src/ or out/, so javac takes none of them for an option
        java = sorted(str(path.relative_to(tmp)) for top in ("src", "out/gen")
                      for path in Path(tmp, top).rglob("*.java") if path.is_file())
        # the system image holds Android's java.* classes (see the Dockerfile); it has no StringConcatFactory,
        # hence stringConcat=inline, as the Android Gradle plugin does
        run("Compiling the Java code (javac)", JAVA + "javac", "--system", f"{SDK}/system", "-XDstringConcat=inline",
            "-source", "17", "-target", "17", "-proc:none", "-Xlint:deprecation", "-Xlint:unchecked",
            "-cp", ANDROID, "-d", "out/classes", *java)
        shutil.make_archive(f"{tmp}/out/classes", "zip", f"{tmp}/out/classes")
        os.mkdir(f"{tmp}/out/dex")
        run("Converting it for Android (d8)", JAVA + "java", "-cp", f"{SDK}/lib/d8.jar", "com.android.tools.r8.D8",
            "--release", "--lib", ANDROID, "--min-api", "26", "--output", "out/dex", "out/classes.zip")
        with zipfile.ZipFile(f"{tmp}/out/app.zip", "a", zipfile.ZIP_DEFLATED) as linked:
            for dex in sorted(Path(tmp, "out/dex").glob("*.dex")):
                linked.write(dex, dex.name)
        run("Lining up the APK (zipalign)", f"{SDK}/zipalign", "4", "out/app.zip", "out/aligned.apk")
        store, word = keystore(app, run)
        run("Signing the APK (apksigner)", *APKSIGNER, "sign", "--ks", store, "--ks-pass", f"file:{word}",
            "--v4-signing-enabled", "false", "--out", "out/app.apk", "out/aligned.apk")
        run("Checking the signature (apksigner verify)", *APKSIGNER, "verify", "out/app.apk")
        apk = open(f"{tmp}/out/app.apk", "rb")
        answer.update(ok=True, sha256=hashlib.file_digest(apk, "sha256").hexdigest())
        log.append(f"Built {answer['package']} version {version}: {os.path.getsize(apk.name):,} bytes\n")
    except Stop as stop:
        log.append(f"{stop}\n")
    except Exception:
        traceback.print_exc()
        log.append("The builder itself went wrong. That is not your app's fault.\n")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    answer["log"] = "".join(log)[-LOG:]
    return answer, apk if answer["ok"] else None


class Builder(BaseHTTPRequestHandler):
    """Asks nobody who they are: only the gate and the desk share a network with it."""

    timeout = 30  # seconds a silent client may hold a thread

    def log_message(self, format: str, *args: object) -> None:
        pass

    def reply(self, status: int, body: bytes, kind: str = "text/plain; charset=utf-8", more: int = 0) -> None:
        """more: the bytes that the caller writes after the body."""
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body) + more))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        self.reply(*((200, b"ok") if self.path == "/healthz" else (404, b"not found")))

    def do_POST(self) -> None:
        if self.path != "/build":
            return self.reply(404, b"not found")
        size = self.headers.get("Content-Length", "")
        if not re.fullmatch("[0-9]{1,12}", size):
            return self.reply(411, b"Content-Length is required")
        app, version, left = self.headers.get("X-App", ""), self.headers.get("X-Version", ""), int(size)
        no = None
        if left > BODY:
            no = 413, f"the source may be at most {BODY >> 20} MB".encode()
        elif not APP.fullmatch(app) or not VERSION.fullmatch(version):
            no = 400, b"X-App is an app id and X-Version a number from 1"
        if no:
            # its body is read all the same, and dropped: a client still sending would see a broken pipe, not the answer
            left = min(left, 8 * BODY)
            while left > 0 and (chunk := self.rfile.read(min(left, 2**16))):
                left -= len(chunk)
            return self.reply(*no)
        body = self.rfile.read(left)
        if len(body) < left:
            return  # the client hung up
        start = time.monotonic()
        with lock:
            answer, apk = build(app, version, body)
        print(f"{app} {version}: {'built' if answer['ok'] else 'failed'}, {time.monotonic() - start:.1f}s", flush=True)
        head = json.dumps(answer).encode()
        if not apk:
            return self.reply(200, head, "application/json")
        with apk:  # the last member of the answer, in base64, a piece at a time
            self.reply(200, head[:-1] + b', "apk": "', "application/json", (apk.seek(0, os.SEEK_END) + 2) // 3 * 4 + 2)
            apk.seek(0)
            while piece := apk.read(PIECE):
                self.wfile.write(base64.b64encode(piece))
            self.wfile.write(b'"}')


class Server(ThreadingHTTPServer):
    request_queue_size = 128  # with the usual 5, callers that arrive together are turned away

    def process_request(self, request, client_address) -> None:
        # gVisor does not count threads against --pids-limit: without a limit here, only the memory limit
        # would stop a crowd of silent callers, and that ends the whole container
        if threading.active_count() > CALLERS:
            return self.shutdown_request(request)
        super().process_request(request, client_address)

    def handle_error(self, request, client_address) -> None:
        # a caller who hung up is no news, and anyone on the network could fill the log with them
        if not isinstance(sys.exc_info()[1], ConnectionError):
            super().handle_error(request, client_address)


def main() -> None:
    os.umask(0o077)  # sources and keys are for this user alone
    resource.setrlimit(resource.RLIMIT_FSIZE, (FILE, FILE))  # the tools inherit it
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))  # process 1 only gets the signals it asks for
    # a header line: http.server takes 100 of 64 KB from each caller, and 32 such callers took 790 MiB
    setattr(http.client, "_MAXLINE", 1024)
    Server(("0.0.0.0", 8080), Builder).serve_forever()


if __name__ == "__main__":
    unpack() if sys.argv[1:] == ["unpack"] else main()
