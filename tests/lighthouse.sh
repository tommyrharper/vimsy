#!/bin/sh
# The Lighthouse end to end, in containers only: the server, gate and box as compose.yml runs them, beside a
# throwaway player's computer that installs the game, is linked to the box and plays the zone with the bot.
#   tests/lighthouse.sh                     needs Docker with Compose, curl and the internet (images, Neovim)
#   BOX_RUNTIME=runc tests/lighthouse.sh    where gVisor's runsc is not installed
# One function a check, run in the order of the list at the end. Not in tests/run.sh: it takes minutes.
cd "$(dirname "$0")/.." || exit 1
export VIMSY_PORT="${VIMSY_PORT:-18090}" BOX_PORT="${BOX_PORT:-18091}" DESK_PORT="${DESK_PORT:-18092}"
export VIMSY_URL=http://server:8080 VIMSY_BOX=http://gate:8080 # as the player's container reaches them
project=vimsylh
player=$project-player
central=http://127.0.0.1:$VIMSY_PORT
box=http://127.0.0.1:$BOX_PORT
desk=http://127.0.0.1:$DESK_PORT
home=/root/.vimsy
nvim=$home/nvim/bin/nvim

compose() { docker compose -p "$project" -f compose.yml -f tests/lighthouse/runner.yml "$@"; }
down() {
  docker rm -f "$player" >/dev/null 2>&1
  compose down -v --remove-orphans --rmi local >/dev/null 2>&1
  docker rmi "$player" >/dev/null 2>&1
}
# In the player's container; ssh never runs on this computer.
there() { docker exec -e VIMSY_HOME=$home "$@"; }
# On the box as the player: a program there, fed this function's stdin.
ssh_there() { there -i "$player" timeout 60 ssh -o ConnectTimeout=20 lighthouse "$@"; }
headers() { curl -sS -m 5 -o /dev/null -D - "$@" | tr -d '\r'; }

# Server, gate and box, built from this checkout.
stack() {
  out=$(compose up -d --build 2>&1) || {
    printf '%s\n' "$out" | tail -30
    return 1
  }
  i=0
  until curl -fsS -m 2 "$central/api/v1/version" >/dev/null 2>&1 && curl -fsS -m 2 "$box/info" >/dev/null 2>&1; do
    i=$((i + 1))
    [ $i -lt 90 ] || {
      echo "the server or the box never came up"
      return 1
    }
    sleep 1
  done
}

# The machine this runs on may face the internet: nothing of the stack listens beyond the loopback.
ports() {
  open=$(docker ps --filter "label=com.docker.compose.project=$project" --format '{{.Ports}}' | tr ',' '\n' |
    grep -e '->' | grep -v '127\.0\.0\.1:')
  [ -z "$open" ] || {
    echo "published beyond 127.0.0.1: $open"
    return 1
  }
}

# A fresh computer for the player, on the network a real one reaches the server by.
machine() {
  out=$(docker build -q -t "$player" tests/lighthouse 2>&1) || {
    printf '%s\n' "$out" | tail -30
    return 1
  }
  docker run -d --name "$player" --network "${project}_default" -e HOME=/root -v "$PWD/tests:/tests:ro" "$player" \
    sleep infinity >/dev/null
}

# The keeper adds a player, and the install line from the keeper's page runs there as on the player's computer.
# The admin key and the line with the token are never shown.
install() {
  key=$(compose exec -T server cat /state/admin.key) || return 1
  admin() { # path, then curl's own arguments
    path=$1
    shift
    printf 'header = "Authorization: Bearer %s"\n' "$key" | curl -fsS -m 10 -K - "$central$path" "$@"
  }
  admin /admin/api/players -H 'Content-Type: application/json' -d '{"name": "Robin", "lighthouse": true}' >/dev/null || {
    echo "the server would not add a player"
    return 1
  }
  admin /admin/api | there -i -e VIMSY_NO_START=1 "$player" python3 -c '
import json, subprocess, sys
line = next(p["install"] for p in json.load(sys.stdin)["players"] if p["label"] == "Robin")
sys.exit(subprocess.run(line, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL).returncode)' || {
    echo "the installer failed"
    return 1
  }
  there "$player" "$nvim" --version >/dev/null || {
    echo "the installer brought no Neovim that runs"
    return 1
  }
}

# The game's first sync names the player on the server, which hands back the Lighthouse.
link() {
  out=$(there -w $home/game "$player" timeout 60 "$nvim" --clean --headless --cmd 'let g:vimsy_nostart = 1' -u init.lua \
    -c 'luafile /tests/lighthouse/link.lua' 2>&1)
  case $out in
  *'LINK OK'*) ;;
  *)
    printf '%s\n' "$out"
    return 1
    ;;
  esac
  there "$player" python3 -c '
import json
flags = json.load(open("/root/.vimsy/journal/progress.json"))["flags"]
box = json.load(open("/root/.vimsy/state.json"))["box"]
assert flags.get("lighthouse") is True and box["user"] == "robin" and box["url"] == "http://gate:8080", (flags, box)'
}

# The zone, played by the bot in the installed game: every mission with its own answer, for three stars each.
zone() {
  out=$(there -w $home/game -e VIMSY_TEST=1 -e BOT_ZONE=lighthouse -e BOT_PATIENCE=30000 "$player" \
    timeout 900 "$nvim" --clean -u init.lua --headless -c 'luafile /tests/bot.lua' 2>&1)
  printf '%s\n' "$out" | grep -aq '^BOT OK' || {
    printf '%s\n' "$out" | tail -60
    return 1
  }
  printf '%s\n' "$out" | grep -ao '[[:upper:]][[:alnum:] ]*stars [0-9].*' # past what the bot's own keys echo
  there "$player" python3 -c '
import json
s = json.load(open("/root/.vimsy/journal/progress.json"))
stars = {i: d["stars"] for i, d in s["done"].items() if i.startswith("lighthouse.")}
assert stars and min(stars.values()) == 3, stars
assert "port" in s["pets"] and {"remote", "liftoff", "zone:lighthouse"} <= set(s["badges"]), (s["pets"], s["badges"])'
}

# What ssh saw when it first knocked is the fingerprint the game told the player to expect.
fingerprint() {
  there "$player" python3 -c '
import json, subprocess
told = json.load(open("/root/.vimsy/state.json"))["box"]["fingerprint"]
seen = subprocess.run(["ssh-keygen", "-lf", "/root/.ssh/known_hosts"], capture_output=True, text=True).stdout
assert told.startswith("SHA256:") and f" {told} " in seen, (told, seen)'
}

# The postcard from the zone, as the world gets it: a page that cannot act for the site that serves it.
pages() {
  size=$(($(curl -fsS -m 5 "$box/u/robin/" | wc -c)))
  head=$(curl -sS -m 5 -I "$box/u/robin/" | tr -d '\r')
  for want in 'HTTP/1.[01] 200' "Content-Length: $size\$" 'Content-Security-Policy: sandbox allow-scripts;.*connect-src .none.' \
    'Referrer-Policy: no-referrer$'; do
    printf '%s\n' "$head" | grep -qi "^$want" || {
      echo "HEAD /u/robin/ lacks: $want"
      printf '%s\n' "$head"
      return 1
    }
  done
  [ "$size" -gt 0 ] || return 1
  for path in /u/robin/ /u/robin /u/robin/none /u/nobody/ /info /healthz /ssh /none; do
    for want in 'X-Content-Type-Options: nosniff$' 'Cache-Control: no-store$'; do
      headers "$box$path" | grep -qi "^$want" || {
        echo "$path lacks: $want"
        return 1
      }
    done
  done
}

# A project copied into public brings its .git and .env along: nothing behind a dot is a page.
dots() {
  ssh_there sh <<'EOF' || return 1
mkdir -p public/.git public/sub && cd public && echo fine >ok.txt && echo secret >.env && echo secret >.git/config &&
  ln -sf .env env.txt && ln -sf ../.env sub/index.html && ln -sf /etc/hostname far.txt
EOF
  for path in .env %2eenv .git/config .git/ .git env.txt sub/ far.txt ok.txt/../.env; do
    code=$(curl -sS -m 5 --path-as-is -o /dev/null -w '%{http_code}' "$box/u/robin/$path")
    [ "$code" = 404 ] || {
      echo "/u/robin/$path answers $code, not 404"
      return 1
    }
  done
  [ "$(curl -fsS -m 5 "$box/u/robin/ok.txt")" = fine ] || {
    echo "/u/robin/ok.txt is not served"
    return 1
  }
}

# The box is an island: from inside it the gate answers, and not the game's server beside it, the builder, the desk or the internet.
island() {
  address() { docker inspect -f "{{(index .NetworkSettings.Networks \"${project}_$2\").IPAddress}}" "$(compose ps -q "$1")"; }
  ssh_there python3 - "$(address gate inner):8080" "$(address server default):8080" "$(address builder forge):8080" "$(address desk agents):8081" 1.1.1.1:443 <<'EOF'
import socket, sys


def answers(where):
    host, port = where.split(":")
    try:
        socket.create_connection((host, int(port)), 4).close()
    except OSError:
        return False
    return True


gate, *beyond = sys.argv[1:]
assert answers(gate), f"the box does not reach its own gate at {gate}"
reached = [where for where in beyond if answers(where)]
assert not reached, f"the box reached {reached}"
EOF
}

# A player cannot fill the disk of the machine the box runs on: what they may write to is in memory, and small.
disk() {
  ssh_there python3 - <<'EOF'
import os

small = ["/home", "/tmp", "/var/tmp", "/dev/shm"]
for folder, folders, files in os.walk("/"):
    folders[:] = [f for f in folders if os.path.join(folder, f) not in small + ["/proc", "/sys", "/dev/mqueue"]]
    for path in (os.path.join(folder, name) for name in folders + files):
        if os.access(path, os.W_OK) and not os.path.islink(path) and not os.stat(path).st_rdev:
            raise SystemExit(f"a player can write to {path}")
for folder in [os.path.expanduser("~")] + small[1:]:
    try:
        with open(folder + "/big", "wb") as big:
            for _ in range(200):
                big.write(bytes(2**20))
        raise SystemExit(f"200 MB fit in {folder}")
    except OSError:
        pass
    finally:
        os.remove(folder + "/big")
EOF
}

# sshd sees every player come from the gate's one address: one player's wrong key shuts the door on nobody's right
# one, and a first knock has the time to compare the fingerprint.
slips() {
  there -i "$player" sh -s <<'EOF' || return 1
ssh-keygen -q -t ed25519 -N '' -f /tmp/wrong </dev/null
sed 's#IdentityFile .*#IdentityFile /tmp/wrong#' ~/.ssh/config >/tmp/wrong.config
for i in 1 2 3 4; do
  timeout 30 ssh -n -F /tmp/wrong.config lighthouse true 2>/dev/null && { echo "a wrong key got in"; exit 1; }
done
timeout 30 ssh -n lighthouse true || { echo "after four wrong keys the right one is turned away"; exit 1; }
EOF
  grace=$(compose exec -T sshd /usr/sbin/sshd -T 2>/dev/null | awk 'tolower($1) == "logingracetime" { print $2 }')
  [ "${grace:-0}" -ge 120 ] || {
    echo "sshd waits ${grace:-no} seconds for a login: too short to compare a fingerprint"
    return 1
  }
}

# Without the keeper's yes there is no way in: a game that joined the scoreboard by itself, as anyone's may, and one
# the server never met.
strangers() {
  there -i "$player" sh -s <<'EOF'
mkdir -p /tmp/joined /tmp/unknown
curl -fsS -m 10 -H 'Content-Type: application/json' -d '{"public": true, "lighthouse": true}' http://server:8080/api/v1/join |
  python3 -c 'import json, sys
json.dump({"server": "http://server:8080", "token": json.load(sys.stdin)["token"]}, open("/tmp/joined/config.json", "w"))' || exit 1
printf '{"server": "http://server:8080", "token": "nope"}\n' >/tmp/unknown/config.json
for who in joined unknown; do
  said=$(VIMSY_HOME=/tmp/$who timeout 60 ssh -n -o ConnectTimeout=20 lighthouse true 2>&1)
  code=$?
  case $who:$said in
  joined:*'has not let you in yet'* | unknown:*'does not know this game'*) ;;
  *) code=0 ;;
  esac
  [ $code = 255 ] || { echo "$who: ssh ended $code and said: $said"; exit 1; }
  VIMSY_HOME=/tmp/$who python3 ~/.vimsy/game/tunnel.py key >/dev/null 2>&1 && { echo "$who: sendkey was taken"; exit 1; }
done
exit 0
EOF
}

# A player's Android apps: `lighthouse build` in the shell of a mission, then the link as a phone opens it. The
# strangers' keys are from the check before.
apps() {
  docker cp box/builder/sample "$player:/tmp/sample" >/dev/null 2>&1 || return 1
  there -i "$player" sh -s <<'EOF' || return 1
export GIT_AUTHOR_NAME=Robin GIT_AUTHOR_EMAIL=robin@example.com GIT_COMMITTER_NAME=Robin GIT_COMMITTER_EMAIL=robin@example.com
fail() { echo "$*"; cat /tmp/said; exit 1; }
lighthouse() { # the folder, then what is typed after the word
  (cd "$1" && shift && VIMSY_RC=$VIMSY_HOME/game/shell/rc.bash VIMSY_CTL=/tmp VIMSY_BOX=/tmp \
    bash --noprofile --norc -c '. "$VIMSY_RC"; lighthouse "$@"' - "$@") >/tmp/said 2>&1
  code=$?
  ! grep -q Traceback /tmp/said || fail "a traceback"
}
no() { # the words it says no with, then the folder
  lighthouse "$2" build
  [ $code = 1 ] && grep -q "$1" /tmp/said || fail "$2: ended $code, or without: $1"
}
app() { mkdir "$1" && cp -r /tmp/sample/. "$1" && git -C "$1" init -q && git -C "$1" add . && git -C "$1" commit -qm "First light"; }
note() { cat "/tmp/My_App/.git/lighthouse/$1"; }
status() { curl -sS -m 10 -o /dev/null -w '%{http_code}' "$@"; }

cd /tmp
lighthouse /tmp
[ $code = 1 ] && [ "$(wc -l </tmp/said)" = 5 ] || fail "usage"
no 'not in a git repository' /tmp
mkdir empty && git -C empty init -q
no 'no commit here yet' /tmp/empty
echo hi >empty/hi.txt && git -C empty add . && git -C empty commit -qm hi
no 'no AndroidManifest.xml' /tmp/empty

app My_App
lighthouse /tmp/My_App/src build
[ $code = 0 ] && grep -q '^Built my-app, build 1\.$' /tmp/said && grep -q '█' /tmp/said || fail "the first build ended $code"
url=$(note url)
grep -qF "$url" /tmp/said && [ "$(note build)" = 1 ] || fail "no link"
[ "$(status "$url")" = 200 ] && curl -fsS "$url" | grep -q 'href="my-app.apk"' || fail "the page of the app"
! curl -fsS "$url" | grep -qiw "$(note word)" || fail "the page gives the word away"
apk() { # downloads it, and looks for the word inside
  curl -fsS -D /tmp/head -o /tmp/app.apk "${url}my-app.apk" || fail "no APK"
  for want in 'Content-Type: application/vnd.android.package-archive' 'Content-Disposition: attachment' \
    'X-Content-Type-Options: nosniff' 'Cache-Control: no-store'; do
    grep -qi "^$want" /tmp/head || fail "the APK lacks: $want"
  done
  python3 -c 'import sys, zipfile
sys.exit(zipfile.ZipFile("/tmp/app.apk").read("assets/lighthouse.txt").decode() != sys.argv[1])' "$(note word)" || fail "another word in the APK"
}
apk
cp app.apk first.apk

echo '// more' >>My_App/src/app/hello/MainActivity.java
no '^Commit first' /tmp/My_App
mkdir My_App/assets && echo mine >My_App/assets/lighthouse.txt # the Lighthouse's word wins
git -C My_App add . && git -C My_App commit -qm more
lighthouse /tmp/My_App build
[ $code = 0 ] && [ "$(note build)" = 2 ] && [ "$(note url)" = "$url" ] || fail "the second build ended $code"
apk
! cmp -s app.apk first.apk || fail "the old APK is still there"

sed -i 's/world!");/world!")/' My_App/src/app/hello/MainActivity.java && git -C My_App commit -qam oops
no "MainActivity.java:14: error: ';' expected" /tmp/My_App
grep -q '^The build failed: read the first error above\.$' /tmp/said && [ "$(note build)" = 2 ] || fail "a failed build"
ln -s /etc/passwd My_App/src/link && git -C My_App add . && git -C My_App commit -qm link
no 'is a link' /tmp/My_App

for path in "${url%/*/}/aaaaaaaaaaaaaaaa/" "${url%/*/}/aaaaaaaaaaaaaaaa/my-app.apk" "${url}other.apk" "${url}../"; do
  [ "$(status --path-as-is "$path")" = 404 ] || fail "$path is not 404"
done
git -C My_App archive --format=tar.gz HEAD~2 >source.tgz
key() { # whose, for curl
  python3 -c 'import json, sys
print("header = \"Authorization: Bearer %s\"" % json.load(open(sys.argv[1] + "/config.json"))["token"])' "$1" >/tmp/key
}
send() { # whose key, the app's name, then curl's own arguments
  key "$1"
  name=$2
  shift 2
  status -K /tmp/key -X POST -H "X-App: $name" "$@" http://gate:8080/build
}
head -c 5300000 /dev/zero >large
[ "$(send /tmp/unknown my-app --data-binary @source.tgz)" = 401 ] || fail "a stranger may build"
[ "$(send /tmp/joined my-app --data-binary @source.tgz)" = 403 ] || fail "a player who was not let in may build"
for path in agent run run/tree; do
  [ $path = agent ] && set -- -X POST --data-binary @source.tgz || set --
  [ "$(status -K /tmp/key "$@" http://gate:8080/$path)" = 403 ] || fail "a player who was not let in reaches /$path"
done
[ "$(status -X POST --data-binary @source.tgz http://gate:8080/build)" = 401 ] || fail "a build without a key"
[ "$(send "$VIMSY_HOME" my-app --data-binary @large)" = 413 ] || fail "too large, and taken"
[ "$(send "$VIMSY_HOME" my-app)" = 411 ] || fail "no length, and taken"
[ "$(send "$VIMSY_HOME" ../x --data-binary @source.tgz)" = 400 ] || fail "a bad name, and taken"
rm /tmp/key

for name in two three; do
  app $name
  lighthouse /tmp/$name build
  [ $code = 0 ] || fail "$name ended $code"
done
app four
no 'keeps 3 apps' /tmp/four
mv "$VIMSY_HOME/state.json" /tmp/state.json
lighthouse /tmp/two build
mv /tmp/state.json "$VIMSY_HOME/state.json"
[ $code = 1 ] && grep -q 'no Lighthouse yet' /tmp/said || fail "without a Lighthouse"
EOF
  # the links and the build numbers outlive the gate
  compose restart gate >/dev/null 2>&1 || return 1
  there -i "$player" sh -s <<'EOF'
curl -fsS --retry 20 --retry-delay 1 --retry-all-errors "$(cat /tmp/My_App/.git/lighthouse/url)" 2>/dev/null | grep -q 'Build 2' || {
  echo "the link is gone after a restart"
  exit 1
}
EOF
}

# An AI agent works on a player's app. A stand-in for LifeOS's runner takes the job, and tests/lighthouse/agent.py
# plays the agent with the ticket from its prompt.
agent() {
  job() { compose exec -T runner cat /run/lifeos/job.json; }
  runner() { compose exec -T runner sh -c "echo $1 >/run/lifeos/mode"; }                          # working, over, refuse, lost
  play() { job | there -i "$player" python3 /tests/lighthouse/agent.py "$@"; }                    # a scene
  hand() { compose exec -T gate python -c "$(cat tests/lighthouse/hand.py)" "$@"; }               # what the gate hands over
  ours() { there -w /tmp/planner "$player" git -c user.name=Robin -c user.email=robin@example.com "$@"; }
  typed() { # the exit code and the words it must give, then what is typed after `lighthouse`
    want=$1 words=$2
    shift 2
    said=$(there -w /tmp/planner -e VIMSY_RC=$home/game/shell/rc.bash -e VIMSY_CTL=/tmp -e VIMSY_BOX=/tmp "$player" \
      timeout -s INT --preserve-status "${patience:-120}" bash --noprofile --norc -c '. "$VIMSY_RC"; lighthouse "$@"' - "$@" 2>&1)
    code=$?
    [ $code = "$want" ] && printf '%s\n' "$said" | grep -q "$words" && ! printf '%s\n' "$said" | grep -q Traceback || {
      echo "lighthouse $* ended $code, not $want with: $words"
      printf '%s\n' "$said"
      return 1
    }
  }
  up() { # an address, until it answers
    i=0
    until curl -fsS -m 2 "$1" >/dev/null 2>&1; do
      i=$((i + 1))
      [ $i -lt 30 ] || return 1
      sleep 1
    done
  }
  again() { # the desk starts again, after its files were changed by this Python
    compose exec -T desk python -c "$1" && compose restart desk >/dev/null 2>&1 && up "$desk/healthz"
  }

  # the port answers the agent and nobody else, and the socket is the gate's alone
  [ "$(curl -fsS -m 5 "$desk/healthz")" = ok ] || return 1
  for asked in 'GET /mcp 405' 'GET / 404' 'GET /run 404' 'GET /run/tree 404' 'POST /agent 404' 'POST /healthz 404' 'POST /mcp 411'; do
    set -- $asked
    code=$(curl -sS -m 5 -o /dev/null -w '%{http_code}' -X "$1" "$desk$2")
    [ "$code" = "$3" ] || {
      echo "the desk's port: $1 $2 answers $code, not $3"
      return 1
    }
  done
  for service in sshd builder runner; do
    compose exec -T $service test ! -e /hatch || {
      echo "$service sees the desk's socket"
      return 1
    }
  done
  for path in /runs /refs /run/lifeos; do
    compose exec -T gate test ! -e $path || {
      echo "the gate sees $path"
      return 1
    }
  done
  hand tarballs || return 1

  there -w /tmp "$player" cp -r sample planner && ours init -q -b main && ours add . && ours commit -qm 'First light' || return 1
  typed 1 'has not worked for you yet' watch && typed 1 'has not worked for you yet' fetch &&
    typed 1 '^There is no BRIEF.md in your last commit' agent || return 1
  there -w /tmp/planner "$player" sh -c 'echo "# For: a zebra planner" >BRIEF.md; echo "// more" >>src/app/hello/MainActivity.java'
  typed 1 '^Commit first: the agent starts from your last commit' agent || return 1
  there -w /tmp/planner "$player" ln -s /etc/passwd link
  ours add . && ours commit -qm link || return 1
  typed 1 '^link is a link to another file' agent || return 1
  ours rm -q link && : | there -i -w /tmp/planner "$player" tee BRIEF.md && ours commit -qam empty || return 1
  typed 1 '^BRIEF.md is empty' agent || return 1
  there -w /tmp/planner "$player" sh -c 'yes zebra | head -c 9000 >BRIEF.md' && ours commit -qam long || return 1
  typed 1 '^BRIEF.md is too long: 8 KB' agent || return 1
  there -w /tmp/planner "$player" sh -c 'echo "# For: a zebra planner" >BRIEF.md
    printf "kept.txt export-ignore\\n*.bat eol=crlf\\n" >.gitattributes; echo kept >kept.txt; echo dir >run.bat; printf "a\\r\\nb\\r\\n" >crlf.txt' &&
    ours add . && ours commit -qm Brief || return 1
  runner refuse
  typed 1 'does not count' agent || return 1
  ! compose logs desk 2>&1 | grep -E 'Ticket:|Lighthouse.s agent' || return 1
  runner working
  typed 1 'has not worked for you yet' watch || return 1

  # the first launch: every tool, every trick, and home
  typed 0 'lighthouse watch' agent && typed 1 'still working on your last brief' agent && typed 1 'is still working' fetch || return 1
  patience=5 typed 0 'The agent works on' watch || return 1
  id=$(compose exec -T desk ls /runs | grep -v launches) || return 1
  docker run --rm -v "${project}_refs:/refs" -v "$PWD/tests/lighthouse:/planner:ro" python:3.13-alpine cp -r /planner "/refs/$id" || return 1
  sent=$(ours rev-parse HEAD)
  echo 'staged' | there -i -w /tmp/planner "$player" tee staged.txt >/dev/null && ours add staged.txt || return 1
  there -w /tmp/planner "$player" cp .git/index /tmp/index
  typed 0 'It says:' watch >/tmp/$project.watch 2>&1 &
  watching=$!
  play work || return 1
  wait $watching || {
    cat /tmp/$project.watch
    return 1
  }
  rm /tmp/$project.watch
  typed 0 'It says:' watch || return 1
  for want in 'looks at the list of files' 'reads src/app/hello/MainActivity.java' 'writes src/app/hello/Plan.java, 5 lines' \
    'changes src/app/hello/Plan.java' 'removes notes/deep/old.txt' 'builds: 1 error$' 'builds: it compiles' 'finished' 'A zebra planner'; do
    printf '%s\n' "$said" | grep -q "$want" || {
      echo "watch does not show: $want"
      printf '%s\n' "$said"
      return 1
    }
  done
  typed 0 'git log main..agent --oneline' fetch || return 1
  first=$(ours rev-parse agent)
  there -w /tmp/planner "$player" sh -c 'echo junk | tee .git/lighthouse/index >.git/lighthouse/index.lock'
  typed 0 'git diff main agent --stat' fetch || return 1
  [ "$(ours rev-parse agent)" = "$first" ] && [ "$(ours rev-parse agent^)" = "$sent" ] && [ "$(ours rev-list --count main..agent)" = 1 ] &&
    [ "$(ours log -1 --format='%an %cn %s' agent)" = 'Lighthouse agent Lighthouse agent Agent: A zebra planner' ] &&
    [ "$(ours diff --name-status main agent | tr '\t\n' '  ')" = 'M src/app/hello/MainActivity.java A src/app/hello/Plan.java ' ] || {
    echo "the branch agent is not one commit on top of what was sent"
    ours log --stat -3 agent
    return 1
  }
  [ "$(ours symbolic-ref --short HEAD)" = main ] && [ "$(ours rev-parse HEAD)" = "$sent" ] && there -w /tmp/planner "$player" sh -c \
    'cmp .git/index /tmp/index && [ "$(git status --porcelain)" = "A  staged.txt" ] && [ ! -e .git/lighthouse/index ]' || {
    echo "fetch touched the player's own files"
    return 1
  }
  # the place of one of the three apps above, for the planner
  compose exec -T gate python -c 'import json
apps = json.load(open("/apps/apps.json"))
del apps[next(k for k in apps if k.endswith("/three"))]
json.dump(apps, open("/apps/apps.json", "w"))' && compose restart gate >/dev/null 2>&1 && up "$box/info" || return 1
  ours rm -q -f staged.txt && ours switch -q agent && typed 1 'git switch main' fetch && typed 0 '^Built planner, build 1' build && ours switch -q main || return 1
  there -i "$player" python3 - <<'EOF' || return 1
import contextlib, http.server, io, json, os, socket, subprocess, tarfile, threading

# a Lighthouse that sends what it should not: git says no, and nothing here changes
name = ""
class Evil(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if name == "clear":
            return self.wfile.write(b"\x1b[2J\r\n")
        out = io.BytesIO()
        with tarfile.open(fileobj=out, mode="w:gz") as tar:
            tar.addfile(tarfile.TarInfo(name))
        self.send_response(200)
        for k, v in (("X-Commit", sent), ("X-App", "x"), ("X-Summary", "x"), ("X-State", "done"), ("X-Finished", "1")):
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(out.getvalue())
    def log_message(self, *_): pass
def git(*args): return subprocess.run(["git", "-C", "/tmp/planner", *args], capture_output=True, text=True).stdout.strip()
sent, before = git("rev-parse", "HEAD"), git("rev-parse", "agent")
server = http.server.HTTPServer(("127.0.0.1", 0), Evil)
threading.Thread(target=server.serve_forever, daemon=True).start()
os.mkdir("/tmp/evil")
json.dump({"server": "http://x", "token": "x"}, open("/tmp/evil/config.json", "w"))
json.dump({"box": {"url": "http://127.0.0.1:%d" % server.server_port}}, open("/tmp/evil/state.json", "w"))
for name in ("../x", "/tmp/x", ".git/hooks/post-checkout", "src/.git/config", "a/../../x"):
    done = subprocess.run(["python3", "/root/.vimsy/game/lighthouse.py", "fetch"], cwd="/tmp/planner", env={**os.environ, "VIMSY_HOME": "/tmp/evil"},
                          capture_output=True, text=True)
    assert done.returncode == 1 and "does not trust a file name" in done.stderr, (name, done)
name, sent = "x", "HEAD"
done = subprocess.run(["python3", "/root/.vimsy/game/lighthouse.py", "fetch"], cwd="/tmp/planner", env={**os.environ, "VIMSY_HOME": "/tmp/evil"},
                      capture_output=True, text=True)
assert done.returncode == 1 and "strange answer" in done.stderr, done
assert git("rev-parse", "agent") == before
name = "clear"
done = subprocess.run(["python3", "/root/.vimsy/game/lighthouse.py", "fetch"], cwd="/tmp/planner", env={**os.environ, "VIMSY_HOME": "/tmp/evil"},
                      capture_output=True, text=True)
assert done.returncode == 1 and "That went wrong: [2J" in done.stderr and "\x1b" not in done.stderr, done

# a body nobody reads is not the next request
for path in ("/run", "/healthz", "/none"):
    with socket.create_connection(("gate", 8080), timeout=10) as s:
        inner = b"GET /healthz HTTP/1.1\r\nHost: x\r\n\r\n"
        s.sendall(b"GET %s HTTP/1.1\r\nHost: x\r\nContent-Length: %d\r\n\r\n" % (path.encode(), len(inner)) + inner)
        said = b""
        with contextlib.suppress(ConnectionError):
            while piece := s.recv(4096):
                said += piece
    assert said.count(b"HTTP/1.1 ") == 1 and b"Connection: close" in said, (path, said)
EOF
  play drips && hand full || return 1
  play crowd && [ "$(docker inspect -f '{{.RestartCount}}' $project-desk-1)" = 0 ] || return 1
  play over || return 1

  # the second: the desk starts again in the middle, and then the job ends without a word
  typed 0 'lighthouse watch' agent && play begin && again '' && play go_on || return 1
  runner over
  typed 1 'The agent did not finish. It stopped before it was done' watch && play over && typed 0 'Careful: the agent did not finish' fetch || return 1
  printf '%s\n' "$said" | grep -q "held commit $(printf %.7s "$first") before" && [ "$(ours show agent:half.txt)" = half ] || {
    echo "a run that failed, fetched"
    printf '%s\n' "$said"
    return 1
  }
  runner working

  # two others are at work; one of them has no calls left, and the other no time
  hand launch other && play stranger && hand launch third && typed 1 "busy with other players' apps" agent || return 1
  again 'import json
for who, what in (("other", {"began": 0}), ("third", {"calls": 400})):
    file = f"/runs/{who}/run.json"
    run = json.load(open(file)) | what
    json.dump(run, open(file, "w"))' && play spent && hand ended other '45 minutes' || return 1

  # the runner's answer gets lost: the launch counts, and the run ends by the first call after its time, or for want of a first or a next one
  aged() { again "import json
assert sum(who == '$1' for who, when in json.load(open('/runs/launches.json'))) == 1
file = '/runs/$1/run.json'
run = json.load(open(file))
assert run['job'] == '' and run['state'] == 'running'
json.dump(run | {'$3': run['$3'] - $2}, open(file, 'w'))"; }
  runner lost
  hand launch fourth && aged fourth 2701 began && play over && compose exec -T desk grep -q '"failed"' /runs/fourth/run.json &&
    hand ended fourth '45 minutes' && hand launch fifth && aged fifth 301 began && hand ended fifth 'never arrived' &&
    hand launch sixth && play begin && aged sixth 601 last && hand ended sixth 'stopped before' || return 1
  runner working

  # the third, the fourth that is one too many, and the day's last for everyone
  typed 0 'lighthouse watch' agent && play finish && typed 0 'A second round' watch && typed 1 'That is 3 launches in a day' agent || return 1
  again 'import json, time
json.dump([["x", time.time()]] * 12, open("/runs/launches.json", "w"))' && typed 1 'gone out 12 times in a day' agent || return 1

  compose stop runner >/dev/null 2>&1 && docker run --rm -v "${project}_runner:/r" python:3.13-alpine rm /r/runner.sock || return 1
  typed 1 '^This Lighthouse has no agent\.$' agent && typed 0 'A second round' watch || return 1
  compose stop desk >/dev/null 2>&1
  typed 1 'desk is not answering right now' agent
}

# The box restarts, and it is the same box: what a player left there, their page, and the key ssh knows it by. A home
# its owner locked even to themselves comes back as it was last kept.
restart() {
  for lock in '' 'chmod 000 ~'; do
    ssh_there sh <<EOF || return 1
echo kept >keepsake.txt
$lock
EOF
    compose restart sshd >/dev/null 2>&1 || return 1
    i=0
    until [ "$(ssh_there cat keepsake.txt </dev/null 2>/dev/null)" = kept ]; do
      i=$((i + 1))
      [ $i -lt 20 ] || {
        ssh_there cat keepsake.txt </dev/null
        return 1
      }
      sleep 1
    done
  done
  curl -fsS -m 5 -o /dev/null "$box/u/robin/"
}

down
trap down EXIT
trap 'exit 1' INT TERM
for check in stack ports machine install link zone fingerprint pages dots island disk slips strangers apps agent restart; do
  $check || {
    echo "FAIL lighthouse: $check"
    compose logs --no-color --tail 15 2>&1 | grep -v '#key=' # the server's log names the keeper's page, key and all
    exit 1
  }
  echo "ok   $check"
done
echo "ok   lighthouse"
