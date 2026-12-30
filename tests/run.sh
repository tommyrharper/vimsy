#!/bin/sh
# Every check: content checker and playthrough bot, on the lab fixture and on the real zones.
#   tests/run.sh            all of it, its parts side by side
#   tests/run.sh river      checker and bot for one zone
#   tests/run.sh pocket     one part (PARTS below, or a test_*.py)
cd "$(dirname "$0")/.." || exit 1
PARTS="zones lab say stuck save edit modules cli samples pocket"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

say() { # part, whether it worked
  if [ "$2" = 0 ]; then echo "ok   $1"; else echo "FAIL $1"; tail -60 "$tmp/out"; fail=1; fi
}

# game <VAR=value...> timeout <seconds> $NVIM <arguments>: the game with a home of its own
NVIM="nvim --clean --headless"
game() {
  mkdir -p "$tmp/home"
  env HOME="$tmp/home" VIMSY_HOME="$tmp/home/.vimsy" VIMSY_TEST=1 "$@" > "$tmp/out" 2>&1
}

cli() { env HOME="$tmp/home" VIMSY_HOME="$tmp/home/.vimsy" timeout 120 bin/vimsy check "$1"; }

check() { # name, then VAR=value...
  name=$1; shift
  game VIMSY_TEST= "$@" timeout 120 $NVIM --cmd 'let g:vimsy_nostart = 1' -u init.lua -c "lua require('vimsy.check').cli()"
  say "check $name" $?
}

bot() { # name, then VAR=value...
  name=$1; shift
  game "$@" timeout 900 $NVIM -u init.lua -c 'luafile tests/bot.lua'
  grep -q '^BOT OK' "$tmp/out"; ok=$?
  say "bot $name: $(grep -m1 -o 'BOT FAIL.*' "$tmp/out" || grep 'xp ' "$tmp/out" | tail -1)" $ok
}

part() {
  case $1 in
  lighthouse)
    echo "The Lighthouse's missions run ssh: play it in containers with tests/lighthouse.sh"
    exit 2 ;;
  zones) check zones; bot zones ;;
  # The lab comes with two islands (tests/modules); tests/broken is a module with everything wrong.
  lab)
    check lab VIMSY_ZONES="$PWD/tests/zones" VIMSY_MODULES="$PWD/tests/modules"
    bot lab VIMSY_ZONES="$PWD/tests/zones" VIMSY_MODULES="$PWD/tests/modules" VIMSY_CAP=2 ;;
  say)
    game timeout 60 $NVIM -u init.lua -c 'luafile tests/say.lua' && grep -q '^SAY OK' "$tmp/out"
    say say $? ;;
  stuck)
    game timeout 300 $NVIM --cmd 'let g:vimsy_nostart = 1' -u init.lua -c 'luafile tests/stuck.lua'
    say stuck $? ;;
  save)
    game timeout 60 $NVIM --cmd 'let g:vimsy_nostart = 1' -u init.lua -c 'luafile tests/save.lua'
    say save $? ;;
  edit)
    game VIMSY_ZONES="$PWD/tests/zones" VIMSY_WARP=lab.a timeout 60 $NVIM -u init.lua -c 'luafile tests/edit.lua' &&
      grep -q 'EDIT OK' "$tmp/out" && ! grep -q 'callback:' "$tmp/out"
    say edit $? ;;
  modules)
    game VIMSY_ZONES="$PWD/tests/zones" VIMSY_MODULES="$PWD/tests/broken" VIMSY_WARP=lab.a timeout 60 $NVIM -u init.lua -c 'luafile tests/modules.lua'
    grep -q '^MODULES OK' "$tmp/out"
    say modules $? ;;
  cli)
    cli tests/broken/wreck | sort > "$tmp/out"
    sort tests/broken/expect.txt | cmp -s - "$tmp/out" && cli tests/modules/reef > "$tmp/out"
    say "vimsy check" $? ;;
  # The islands the Boatyard hands out: two sound, and one broken in exactly one place.
  samples)
    cli samples/tidepools > "$tmp/out" 2>&1 && cli samples/myisle > "$tmp/out" 2>&1 && ! cli samples/flotsam > "$tmp/out" 2>&1 &&
      grep -q '^flotsam/zones/flotsam.lua: line 6: ' "$tmp/out" && grep -q '^CHECK FAILED: 1 problem$' "$tmp/out"
    say samples $? ;;
  # Pocket Island: cloned and updated at the Dock, then played with a stand-in for `lighthouse`.
  pocket)
    cli samples/pocket > "$tmp/out" 2>&1
    say "check pocket" $?
    game VIMSY_WARP=yard.slip timeout 90 $NVIM -u init.lua -c 'luafile tests/pocket.lua'
    grep -q '^DOCK OK' "$tmp/out"
    say dock $?
    mv "$tmp/home/.vimsy/modules" "$tmp/modules" && rm -rf "$tmp/home"
    bot pocket BOT_ZONE=pocket BOT_FAKE=lighthouse VIMSY_MODULES="$tmp/modules" PATH="$PWD/tests/pocket:$PATH" ;;
  *.py)
    python3 "$1" > "$tmp/out" 2>&1
    say "$1" $? ;;
  *) check "$1" CHECK_ZONE="$1"; bot "$1" BOT_ZONE="$1" ;;
  esac
}

if [ -n "$1" ]; then
  part "$1"
else
  set -- $PARTS tests/test_*.py server/test_*.py
  # one for each processor: more, and parts run out of time
  printf '%s\n' "$@" | xargs -P "$(getconf _NPROCESSORS_ONLN)" -I {} sh -c '"$0" "$1" > "$2/${1##*/}.log" 2>&1' tests/run.sh {} "$tmp" || fail=1
  for p; do cat "$tmp/${p##*/}.log"; done
fi
exit $fail
