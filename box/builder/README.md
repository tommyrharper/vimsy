# The app builder

A locked-down container that turns a tiny Android source tree into a signed APK, without Gradle.
Nothing in the source is ever run: `aapt2`, `javac` (no annotation processing) and `d8` only read it.

## Source

- `AndroidManifest.xml` at the top, required. Leave `<uses-sdk>` out: the builder sets minimum 26 and target 35.
- `src/`: at least one `.java` file. Java 17 (lambdas, records, `var`), checked against the classes a phone has.
- `res/` and `assets/`: optional. Everything else in the tarball is ignored. `sample/` is the smallest app.

## Interface

It asks nobody who they are: only the gate (`box/gate.py`) and the desk (`box/desk.py`) share its network.
`GET /healthz` answers `ok`. `POST /build` takes a gzip tarball of the source as its body, and these headers:
- `X-App`: `^[a-z0-9][a-z0-9-]{0,39}$`. Each id gets a signing key of its own, made on its first build and kept in the volume `/keys`. Without that key a phone refuses every later version of the app.
- `X-Version`: a whole number from 1 to 999999999: versionCode and versionName, whatever the manifest says.
- `Content-Length`: required, at most 5 MB.

The answer is 200 with JSON: `ok`, `log`, `package` and, when `ok`, `sha256` and, last, `apk` (base64).
A source that cannot be built (not a tarball, a link in it, a mistake in the Java) is also a 200, with `ok` false.
`log` is for the player: each step by name, the tools' own messages with paths as they know them, the last 20000 characters.
Otherwise: 400 bad `X-App` or `X-Version`, 411 no `Content-Length`, 413 too large, 431 a header line over 1 KB.
A connection closed without an answer means try again: over 32 callers at once, or the container restarted.
Limits: 2000 files and 20 MB unpacked, 60 s for one tool and 120 s for a build, one build at a time (others wait).
Each tool has a memory limit of its own: 256 MiB of heap for a JVM, 384 MiB for the others (a picture may have about 9700 x 9700 points).

## Running and testing

`box/compose.yml` runs it, and the test runs it the same way: `--read-only --tmpfs /tmp:size=128m --memory 768m --pids-limit 256 --cap-drop ALL --security-opt no-new-privileges`, a volume on `/keys`, a restart policy, and only an internal network.
Test it from the top of the repository: `python3 box/builder/test_builder.py`, with `BOX_RUNTIME=lifeos-guest` in front for gVisor.

## Measured (December 2026, 20 cores; never on a phone or an emulator, only with the tools' own checks)

- Image: 410 MB in `docker images`, 124 MB as `docker save` writes it. The test: about 22 s under runc, about 45 s under gVisor.
- The sample: 1.1 s under runc, 2.5 to 3.2 s under gVisor. An app's first build also makes its key: 1.5 to 2.5 s and 3.4 to 5.5 s.
- Memory: the sample needs about 100 MiB (gVisor: built at 96m, killed at 64m). The heaviest source found (a 5 MB body, a picture of 9700 x 9700 points, a 21 MB APK; 6 s under runc) peaked at 426 MiB alone, and at 588 MiB under runc and 600 MiB under gVisor with 32 callers sending it at once.
  Hence 768m: over the limit gVisor ends the whole container, not only the build. The builder holds a caller's body but never an APK: that leaves in pieces from its file.
- `/tmp`: the sample uses 0.1 MiB, that heaviest source 85 MiB. Hence 128m.
