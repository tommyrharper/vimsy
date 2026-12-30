"""python3 box/builder/test_builder.py: the image is built, a builder started with production's limits, and
Google's own tools inside it judge the APKs that come back. BOX_RUNTIME=lifeos-guest runs it under gVisor."""

from __future__ import annotations

import base64
import hashlib
import http.client
import io
import json
import os
import re
import socket
import struct
import subprocess
import tarfile
import time
import zipfile
import zlib
from collections.abc import Mapping
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
IMAGE = "vimsybuild"
NAME = f"vimsybuild-test-{os.getpid()}"
MAIN = "src/app/hello/MainActivity.java"
SAMPLE = {str(path.relative_to(HERE / "sample")): path.read_text() for path in (HERE / "sample").rglob("*") if path.is_file()}
# resources, an asset, a version of its own in the manifest, and Java that needs the generated R
RES = {
    "AndroidManifest.xml": SAMPLE["AndroidManifest.xml"].replace('"Hello"', '"@string/name"').replace("package=", 'android:versionCode="99" package='),
    "res/values/strings.xml": '<resources><string name="name">Hello res</string><string name="greeting">Hello from a layout</string></resources>',
    "res/layout/main.xml": """<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent" android:layout_height="match_parent" android:gravity="center">
    <TextView android:id="@+id/greeting" android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="@string/greeting" />
</LinearLayout>
""",
    "assets/note.txt": "kept as it is",
    MAIN: """package app.hello;

import android.app.Activity;
import android.os.Bundle;
import android.widget.TextView;

public class MainActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.main);
        TextView greeting = findViewById(R.id.greeting);
        greeting.setText(R.string.greeting);
    }
}
""",
}
# Java 17: a lambda, a record, var, a switch expression and a string put together at run time; and a file to ignore
MODERN = SAMPLE | {"build.gradle": "never read", MAIN: """package app.hello;

import android.app.Activity;
import android.os.Bundle;
import android.widget.Button;

public class MainActivity extends Activity {
    record Tap(int count) {}

    private int taps;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        var button = new Button(this);
        button.setText("Tap me");
        button.setOnClickListener(view -> {
            var tap = new Tap(++taps);
            button.setText(switch (tap.count()) {
                case 1 -> "Once";
                default -> "Taps: " + tap.count();
            });
        });
        setContentView(button);
    }
}
"""}
CHECK = """cat > /tmp/check.apk
apksigner verify --verbose --print-certs --min-sdk-version 26 /tmp/check.apk
aapt2 dump badging /tmp/check.apk
zipalign -c 4 /tmp/check.apk
rm /tmp/check.apk"""
HANGUP = """import socket
for _ in range(20):
    sock = socket.create_connection(("127.0.0.1", 8080))
    sock.sendall(b"POST /build HTTP/1.1\\r\\nContent-Length: 0\\r\\n\\r\\n")
    sock.close()"""
took: list[float] = []  # seconds, one for each call of build()


def docker(*args: str, data: bytes | None = None) -> str:
    done = subprocess.run(["docker", *args], input=data, capture_output=True)
    assert done.returncode == 0, f"docker {' '.join(args)}\n{done.stdout.decode()}{done.stderr.decode()}"
    return done.stdout.decode()


def start(name: str) -> int:
    """A builder with production's limits, and the port it is reached on."""
    with socket.socket() as sock:  # rootless Docker, left to pick, takes ports that are in use on the host
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    docker("run", "-d", "--name", name, "--runtime", os.environ.get("BOX_RUNTIME", "runc"), "--read-only",
           "--tmpfs", "/tmp:size=128m,mode=1777", "--memory", "768m", "--pids-limit", "256", "--cap-drop", "ALL",
           "--security-opt", "no-new-privileges", "-v", f"{name}:/keys", "-p", f"127.0.0.1:{port}:8080", IMAGE)
    return port


def call(port: int, method: str, path: str, body: bytes | None = None, headers: Mapping[str, str] | None = None) -> tuple[int, bytes]:
    conn = http.client.HTTPConnection("127.0.0.1", port, timeout=300)
    try:
        conn.request(method, path, body, headers or {})
        answer = conn.getresponse()
        return answer.status, answer.read()
    finally:
        conn.close()


def ready(port: int) -> None:
    for _ in range(150):
        try:
            if call(port, "GET", "/healthz") == (200, b"ok"):
                return
        except (OSError, http.client.HTTPException):
            pass
        time.sleep(0.2)
    raise AssertionError(f"the builder on port {port} does not answer")


def tarball(files: Mapping[str, str | bytes], *more: tarfile.TarInfo) -> bytes:
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode="w:gz") as tar:
        for name, data in files.items():
            data = data.encode() if isinstance(data, str) else data
            info = tarfile.TarInfo(name)
            info.size = len(data)
            tar.addfile(info, io.BytesIO(data))
        for info in more:
            tar.addfile(info)
    return out.getvalue()


def picture(side: int) -> bytes:
    """A black PNG, small as a file whatever its size: aapt2 unpacks it to four bytes for each point."""
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", side, side, 1, 0, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes(side * ((side + 7) // 8 + 1)), 9)) + chunk(b"IEND", b""))


def odd(kind: bytes) -> tarfile.TarInfo:
    info = tarfile.TarInfo("src/Odd.java")
    info.type, info.linkname = kind, "/etc/passwd"
    return info


def build(port: int, source: Mapping[str, str | bytes] | bytes, app: str = "hello", version: object = 1) -> tuple[int, dict]:
    body = source if isinstance(source, bytes) else tarball(source)
    began = time.monotonic()
    status, raw = call(port, "POST", "/build", body, {"X-App": app, "X-Version": str(version)})
    took.append(time.monotonic() - began)
    return status, json.loads(raw) if status == 200 else {}


def built(port: int, source: Mapping[str, str | bytes], app: str = "hello", version: int = 1) -> tuple[zipfile.ZipFile, str, str]:
    """A build that must work: the APK, what apksigner and aapt2 in the container say of it, and who signed it."""
    status, answer = build(port, source, app, version)
    assert status == 200 and answer["ok"] and answer["package"] == "app.hello", answer
    apk = base64.b64decode(answer["apk"])
    assert hashlib.sha256(apk).hexdigest() == answer["sha256"]
    assert answer["log"].endswith(f"Built app.hello version {version}: {len(apk):,} bytes\n"), answer["log"]
    said = docker("exec", "-i", NAME, "sh", "-ec", CHECK, data=apk)
    for line in (f"package: name='app.hello' versionCode='{version}' versionName='{version}' ", "minSdkVersion:'26'\n",
                 "targetSdkVersion:'35'\n", "launchable-activity: name='app.hello.MainActivity'",
                 "(APK Signature Scheme v2): true\n"):
        assert line in said, (line, said)
    opened = zipfile.ZipFile(io.BytesIO(apk))
    assert opened.getinfo("resources.arsc").compress_type == zipfile.ZIP_STORED, "Android 11 and later refuse it deflated"
    return opened, said, re.findall("certificate SHA-256 digest: ([0-9a-f]{64})", said)[0]


def main() -> None:
    docker("build", "-q", "-t", IMAGE, str(HERE))
    try:
        port = start(NAME)
        ready(port)

        # what may be asked
        for app, version in (("Hello", 1), ("-hello", 1), ("a" * 41, 1), ("hello", 0), ("hello", "1.0"), ("hello", "")):
            assert build(port, SAMPLE, app, version)[0] == 400, (app, version)
        assert build(port, b"0" * (5 * 2**20 + 1))[0] == 413
        conn = http.client.HTTPConnection("127.0.0.1", port, timeout=30)
        conn.putrequest("POST", "/build")
        conn.endheaders()
        assert conn.getresponse().status == 411
        conn.close()
        # with the 64 KB a line that http.server allows, the headers of 32 callers took 790 MiB
        assert call(port, "GET", "/healthz", headers={"X-Long": "a" * 1100})[0] == 431

        # the sample, and the key that signs it
        apk, said, signer = built(port, SAMPLE)
        assert "classes.dex" in apk.namelist() and "application: label='Hello'" in said, said
        assert built(port, SAMPLE, version=2)[2] == signer, "a later version is signed by another key"
        print(f"     hello built in {took[-2]:.1f}s with a new key, then in {took[-1]:.1f}s")
        assert built(port, SAMPLE, app="other")[2] != signer, "two apps share a key"
        with ThreadPoolExecutor() as pool:  # at once: the second waits for the first
            assert all(answer.get("ok") for _, answer in pool.map(lambda v: build(port, SAMPLE, version=v), (3, 4)))

        # resources, with the version asked for and not the manifest's own; then newer Java
        assert 'versionCode="99"' in RES["AndroidManifest.xml"]
        apk, said, _ = built(port, RES | {"res/drawable/dot.png": picture(8)}, version=7)
        assert {"res/layout/main.xml", "res/drawable/dot.png", "resources.arsc", "assets/note.txt"} <= set(apk.namelist()), apk.namelist()
        assert apk.read("assets/note.txt") == b"kept as it is" and "application: label='Hello res'" in said, said
        dex = built(port, MODERN)[0].read("classes.dex")
        assert not re.search(rb"java/lang/(Record|invoke|runtime)", dex), "d8 left Java that an Android 8 phone lacks"

        # what javac says reaches the player, with paths as they know them
        broken = SAMPLE[MAIN].replace('world!");', 'world!")')
        assert broken != SAMPLE[MAIN]
        status, answer = build(port, SAMPLE | {MAIN: broken})
        assert status == 200 and not answer["ok"] and "apk" not in answer and answer["package"] == "app.hello", answer
        assert re.search(r"^src/app/hello/MainActivity\.java:14: error: ';' expected$", answer["log"], re.M), answer["log"]
        assert "/tmp" not in answer["log"] and "1 error\nThis step failed" in answer["log"], answer["log"]
        # a class that this JDK has and a phone does not
        answer = build(port, SAMPLE | {"src/app/hello/Web.java": "package app.hello;\nclass Web { java.net.http.HttpClient client; }\n"})[1]
        assert not answer["ok"] and "package java.net.http does not exist" in answer["log"], answer

        # sources that are refused before any tool reads them
        for source, words in ((tarball(SAMPLE | {"../x": "out"}), "'../x' is not allowed"),
                              (tarball(SAMPLE | {"/tmp/x": "out"}), "'/tmp/x' is not allowed"),
                              *((tarball(SAMPLE, odd(kind)), "src/Odd.java is a link or a special file")
                                for kind in (tarfile.SYMTYPE, tarfile.LNKTYPE, tarfile.CHRTYPE, tarfile.FIFOTYPE)),
                              (tarball(SAMPLE | {"res/drawable/icon (1).png": "png"}), "res/drawable/icon (1).png: the name"),
                              (tarball(SAMPLE | {"assets/big": "0" * (21 * 2**20)}), "larger than 20 MB"),
                              (tarball(SAMPLE | {"assets/bomb": "0" * (40 * 2**20)}), "larger than 20 MB"),
                              (tarball(SAMPLE | {f"assets/{n}": "" for n in range(2000)}), "more than 2000 files"),
                              (tarball({MAIN: SAMPLE[MAIN]}), "no AndroidManifest.xml"),
                              (tarball({"AndroidManifest.xml": SAMPLE["AndroidManifest.xml"]}), "no .java file"),
                              (b"not a tarball", "did not arrive as a gzip tarball")):
            status, answer = build(port, source)
            assert status == 200 and not answer["ok"] and "apk" not in answer and words in answer["log"], (words, answer)

        # 50 KB as a file, 1.6 GB unpacked: aapt2 meets its own memory limit, and not the container's, which would end the builder
        answer = build(port, SAMPLE | {"res/drawable/huge.png": picture(20000)})[1]
        assert not answer.get("ok") and "std::bad_alloc" in answer.get("log", ""), answer
        # 20 KB as a tarball, 19 MB as an APK: it leaves in pieces from its file. Held in memory, the APKs of a crowd ended the builder
        apk = built(port, SAMPLE | {"assets/still.png": bytes(19 * 2**20)}, version=6)[0]
        assert apk.getinfo("assets/still.png").compress_size == 19 * 2**20, "the asset was to make the APK large"
        held = int(re.findall(r"VmHWM:\s+(\d+) kB", docker("exec", NAME, "cat", "/proc/1/status"))[0]) >> 10
        assert held < 64, f"the builder itself has held {held} MiB"

        # callers who hang up before their answer: the log is read at the end
        docker("exec", NAME, "python3", "-c", HANGUP)
        # of a crowd of silent callers 32 get a thread and the rest are turned away; it answers again when they leave
        crowd = [socket.create_connection(("127.0.0.1", port)) for _ in range(40)]
        time.sleep(1)
        assert docker("exec", NAME, "sh", "-c", "ls /proc/1/task | wc -l").strip() == "33", "a crowd gets a thread each"
        for sock in crowd:
            sock.close()
        ready(port)

        # nothing is left behind, and the keys are in the volume: they outlive the container's restart
        assert docker("exec", NAME, "sh", "-c", "ls -A /tmp; stat -c %a%n /keys/*").split() == [
            "600/keys/hello.p12", "600/keys/hello.pass", "600/keys/other.p12", "600/keys/other.pass"]
        began = time.monotonic()
        docker("restart", "-t", "60", NAME)
        assert time.monotonic() - began < 30, "the builder does not stop when asked"
        ready(port)
        assert built(port, SAMPLE, version=5)[2] == signer, "the key did not outlive a restart"
        said = subprocess.run(["docker", "logs", NAME], capture_output=True, text=True)
        assert "Traceback" not in said.stdout + said.stderr, "the builder itself went wrong, or logs what strangers do"
        print("ok   builder")
    except BaseException:
        subprocess.run(["docker", "logs", "--tail", "40", NAME])
        raise
    finally:
        subprocess.run(["docker", "rm", "-f", NAME], capture_output=True)
        subprocess.run(["docker", "volume", "rm", "-f", NAME], capture_output=True)


if __name__ == "__main__":
    main()
