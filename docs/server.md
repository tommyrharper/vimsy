# The server

The game needs none of your own: it knows <https://vimsy.lifeos.casa>, for new versions and the scoreboard. Run one for a class or friends, with their own scoreboard, pages (progress, Anki deck) and installer. Or only for the Lighthouse, the machine players `ssh` into.

## A Lighthouse of your own

For the Lighthouse's zone, whichever server your game came from. In a checkout, with Docker:

```sh
BOX_RUNTIME=runc docker compose up -d --build && docker compose logs server
```

1. Open the admin page that the log shows, and add yourself with *Lighthouse* on.
2. *Copy link* there, and paste it into a terminal of the computer you play on: `vimsy lighthouse <server> <key>`.
3. Back in the game, the Keeper waits on the Harbour's point.

Your progress and the scoreboard stay where they are. To unlink, delete `~/.vimsy/lighthouse.json`.

`runc` is for you and people you trust. For anyone else, install [gVisor](https://gvisor.dev/docs/user_guide/install/), leave `BOX_RUNTIME=runc` out, and read [what to know](#the-lighthouse) first.

## Run it

By itself, Python 3.10 or newer and nothing else:

```sh
VIMSY_URL=https://vimsy.example python3 server/server.py    # prints the address of the admin page
```

With the Lighthouse, in Docker with Compose:

```sh
docker compose up -d --build && docker compose logs server  # the log shows it too
```

Both listen on this machine only (`127.0.0.1`). For players elsewhere, put a web server with HTTPS in front and name its addresses in `VIMSY_URL` and `VIMSY_BOX`. It must pass an HTTP/1.1 `Upgrade` through to the gate, as Caddy's `reverse_proxy` does: that is how `ssh` gets in.

## The admin page

- *Add a player*: each gets one line that puts the game on their computer, with their name on it.
- *Lighthouse*: who may log in to your machine. Nobody gets in without it.
- *Scoreboard*: who the whole world sees. Players you added see each other anyway.
- *New visitors*: whether anyone may join from the public game: 5000 in all, 1000 an hour. When it is full, who has not played for 90 days makes room.
- *Curriculum*: every zone with its keys, ideas and challenges, straight from the game.

## Settings

All are environment variables. With Compose, put them in `.env` beside `compose.yml`.

| Variable | What | Default |
| --- | --- | --- |
| `VIMSY_URL` | the server's address as a player's computer reaches it | `http://127.0.0.1:8080` |
| `VIMSY_BOX` | the Lighthouse's gate, likewise. Empty: no Lighthouse, and its zone stays hidden | none (Compose: `http://127.0.0.1:8081`) |
| `VIMSY_STATE` | where players and the keeper's key are kept | `state/` in the checkout |
| `VIMSY_BIND`, `PORT` | where the server listens | `127.0.0.1`, `8080` |
| `VIMSY_LOG` | set to anything: log each request | off |
| `VIMSY_PORT`, `BOX_PORT` | Compose: the ports on this machine | `8080`, `8081` |
| `BOX_RUNTIME` | Compose: the sandbox of the box and the builder. `runc` runs it without gVisor, for players you trust | `runsc` |
| `AGENT_MODEL` | Compose: the model of the [agent](#agent) | `opus` |

The gate (`box/gate.py`) reads `VIMSY_CENTRAL` (the server that knows the players), which `box/compose.yml` sets, and `BOX_HOST`, `BUILDER_HOST`, `BOX_KEYS`, `BOX_APPS`, `BIND` and `PORT`, whose defaults fit it. `BOX_URL` is the gate's public address in the links to apps; without it they use the address the player's game came to.

## The Lighthouse

Four containers. The **gate** faces the web: an `ssh` arrives inside HTTPS as `GET /ssh` with the player's token, the gate asks the server whose it is, hands the player's public key to the box and joins the two. The **box** is where players land: gVisor, no network but the gate, nothing on disk they can write to. Homes live in memory and a copy of each (up to 8 MiB) is kept every minute for the next start. The **builder** is for [apps](#apps), the **desk** for the [agent](#agent).

`/u/<name>/` shows what a player put in `~/public`, to anyone, under a policy that stops a page acting for the site that serves it.

Know before letting strangers in:

- Players share the box: 512 MB of memory, 256 processes, 128 MB of homes. One can use it all up, and what they leave running stays until `docker compose restart sshd`.
- A home over 8 MiB comes back as it was last kept under that size. A folder its owner locked is left out of the copy.
- Taking a player out ends their open `ssh` within two minutes.
- A removed player's login name can be given again, and the next holder finds the old home.
- A restart of the web server in front ends open `ssh` sessions.
- `BOX_RUNTIME=runc` leaves only the container between a player and the machine.

`tests/lighthouse.sh` plays the whole of it in containers.

### Apps

`lighthouse build` in a mission's shell sends the last commit of an Android app to the gate (`POST /build`, `box/apps.py`). The **builder** ([`box/builder`](../box/builder/README.md)) makes a signed APK of it: a sandbox that only the gate and the desk can reach. The player gets the log, a link and its QR code.

- An APK's link (`/a/<code>/`) is public to whoever holds it. It stays the same from build to build, also when the player is removed: to take an app away, delete it from the volume `apps`.
- Each player: 3 apps, 20 builds an hour, 5 MB of source, 16 MB an APK. One build at a time for everyone; the others are told to try again.
- Volume `apps`: the APKs, and `apps.json` with their links and build numbers. Volume `signing`: the key of each app. Back both up: without its key or its build number a phone refuses an app's next version.

### Agent

`lighthouse agent` sends the last commit of an app, with a `BRIEF.md` in it, to the **desk** (`box/desk.py`). An AI agent changes a copy of it as the brief asks, `lighthouse watch` follows it, and `lighthouse fetch` brings the result home as the branch `agent`.

- It needs LifeOS, which runs the agent as a confined job on the keeper's AI plan. Without LifeOS's socket in the desk (`box/lifeos.yml`) players read that this Lighthouse has no agent.
- The job has the desk's tools: list, read, write, edit and remove files of that one copy, build it, finish. LifeOS adds only `Read`, for files attached to the job (there are none), and `ToolSearch`. Each call needs the run's ticket, which dies with the run. The gate reaches the desk over a unix socket; the box cannot reach it at all.
- Limits: 3 launches a player and 12 in all in 24 hours, 2 runs at once, 45 minutes and 400 calls a run. LifeOS lets nobody stop a job from here: one that runs out of time finds its ticket dead.
- The desk is on the default network too, because its port is published on the host's loopback.
- On the networks it shares, the ticket is the only barrier to its tools.
- Volume `runs`: each player's last run, and the launches of the last day.
- Volume `refs`: what you let the agent read besides the app, such as the code of a player's planner, in a folder named after the player's id (`id` in `/admin/api`). The agent can quote all of it to that player, so leave secrets out. The desk cannot write there, so `docker cp` goes through another container:

```sh
docker run --rm -v lighthouse_refs:/refs -v "$PWD/planner:/planner:ro" python:3.13-alpine cp -r /planner /refs/<player id>
```

## On LifeOS

The self-hosting system behind <https://vimsy.lifeos.casa>. Three modules: this repository (the server; its page there is the owner's own as a player), `admin/` (the admin page, at an address of its own) and `box/` (the Lighthouse, a stack LifeOS adopts). `server/site.json` names the central server and its Lighthouse. A guest's copy relays to that central server, has no public address and runs no Lighthouse.

```sh
lifeos deploy . && lifeos deploy admin
cd box && docker compose -f compose.yml -f lifeos.yml up -d --build && lifeos deploy .   # the first time; then only the deploy
```
