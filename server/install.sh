#!/bin/sh
# Vimsy's installer: curl -fsSL <server>/i | sh
# A key behind it (sh -s -- <key>) links the game to the player it belongs to.
# All it touches: ~/.vimsy, its links in ~/.local/bin, and one PATH line in your shell's start file.
{ # nothing runs before all of it has arrived
set -eu

URL="@URL@"
NVIM=v0.12.6
TOKEN=${1:-}
DIR=${VIMSY_HOME:-$HOME/.vimsy}
BIN=$HOME/.local/bin

say() { printf '  %s\n' "$*"; }
die() {
  printf '\n  Vimsy could not install: %s\n\n' "$*" >&2
  exit 1
}

case $TOKEN in *[!A-Za-z0-9_-]*) die "that key has a typo. Copy the whole line from your Vimsy page." ;; esac
for tool in curl tar; do
  command -v "$tool" >/dev/null 2>&1 || die "this computer has no $tool."
done

umask 077
mkdir -p "$DIR"
tmp=$(mktemp -d "$DIR/install.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

printf '\n'
say "Fetching Vimsy..."
curl -fsSL -m 120 "$URL/dl/vimsy.tar.gz" -o "$tmp/game.tar.gz" || die "the download failed. Are you online?"
mkdir "$tmp/game"
tar -xzf "$tmp/game.tar.gz" -C "$tmp/game"
[ -f "$tmp/game/init.lua" ] || die "the download was not the game."
rm -rf "$DIR/game.old" "$DIR/game.new"
[ ! -d "$DIR/game" ] || mv "$DIR/game" "$DIR/game.old"
mv "$tmp/game" "$DIR/game"
if [ -n "$TOKEN" ]; then
  printf '{"server": "%s", "token": "%s"}\n' "$URL" "$TOKEN" >"$DIR/config.json"
elif [ ! -f "$DIR/config.json" ]; then
  printf '{"server": "%s"}\n' "$URL" >"$DIR/config.json"
fi

# The game brings its own Neovim, the one it is tested with, so nothing here depends on yours.
case "$(uname -s)-$(uname -m)" in
Darwin-arm64) asset=nvim-macos-arm64 sum=1dbd148222b051ba6c307c4d17a318ed083df018a4f6a5a0ce46955ffc9ab87b ;;
Darwin-x86_64) asset=nvim-macos-x86_64 sum=481424f1dbc85f637d57e47d27d042aa9c883e5a4fe9ee64fc4ee9573b221998 ;;
Linux-x86_64) asset=nvim-linux-x86_64 sum=474430d53e6264f6d6dd18db42d6dc9df3a1b56ca9e88a325bbf860e1a811d87 ;;
Linux-aarch64 | Linux-arm64) asset=nvim-linux-arm64 sum=8f1f64a0bdb97247034038c3823c6cbad5bdf9ecd5751b85494b71c3ee04c815 ;;
*) asset= ;;
esac
have() { "$DIR/nvim/bin/nvim" --version 2>/dev/null | head -1; }
if [ -n "$asset" ] && [ "$(have)" != "NVIM $NVIM" ]; then
  say "Fetching Neovim, the editor it runs in..."
  if curl -fsSL -m 300 "https://github.com/neovim/neovim/releases/download/$NVIM/$asset.tar.gz" -o "$tmp/nvim.tar.gz"; then
    if command -v sha256sum >/dev/null 2>&1; then
      got=$(sha256sum <"$tmp/nvim.tar.gz")
    else
      got=$(shasum -a 256 <"$tmp/nvim.tar.gz")
    fi
    [ "${got%% *}" = "$sum" ] || die "the Neovim download was damaged. Run the same line again."
    tar -xzf "$tmp/nvim.tar.gz" -C "$tmp"
    if "$tmp/$asset/bin/nvim" --version >/dev/null 2>&1; then
      rm -rf "$DIR/nvim"
      mv "$tmp/$asset" "$DIR/nvim"
    fi
  fi
fi
if [ -z "$(have)" ]; then
  command -v nvim >/dev/null 2>&1 && nvim --headless --clean -c 'if has("nvim-0.10") | qall | else | cquit | endif' >/dev/null 2>&1 ||
    die "Neovim $NVIM does not run on this computer. Install Neovim 0.10 or newer, then run the same line again."
fi

mkdir -p "$BIN"
ln -sf "$DIR/game/bin/vimsy" "$BIN/vimsy"
# A computer with no Neovim of its own gets the game's as `nvim` too.
command -v nvim >/dev/null 2>&1 || [ ! -x "$DIR/nvim/bin/nvim" ] || ln -sf "$DIR/nvim/bin/nvim" "$BIN/nvim"

# New terminal windows find the vimsy command through this line.
path_line() {
  grep -qs '# Vimsy' "$1" || printf '\nexport PATH="$HOME/.local/bin:$PATH"  # Vimsy\n' >>"$1"
}
first=
case ":$PATH:" in
*":$BIN:"*) ;;
*)
  first=1
  case ${SHELL:-} in
  */zsh) path_line "$HOME/.zshrc" ;;
  */bash)
    path_line "$HOME/.bashrc"
    # a login bash reads only the first of these it finds, so never make one that hides another
    if [ -f "$HOME/.bash_profile" ]; then
      path_line "$HOME/.bash_profile"
    elif [ -f "$HOME/.bash_login" ]; then
      path_line "$HOME/.bash_login"
    else
      path_line "$HOME/.profile"
    fi
    ;;
  *) path_line "$HOME/.profile" ;;
  esac
  ;;
esac

if [ "$(uname -s)" = Darwin ] && ! xcode-select -p >/dev/null 2>&1; then
  say "Your Mac is about to offer its developer tools (Python and Git, for later levels)."
  say "Click Install in that window. They can download while you play."
  xcode-select --install >/dev/null 2>&1 || true
fi

say "Vimsy is ready. To play, type: vimsy"
printf '\n'
if [ -z "${VIMSY_NO_START:-}" ] && [ -t 1 ] && (: </dev/tty) 2>/dev/null; then
  rm -rf "$tmp"
  export VIMSY_FIRST=$first
  exec "$DIR/game/bin/vimsy" </dev/tty
fi
}
