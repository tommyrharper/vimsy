# Vimsy's practice shell: plain bash plus a few helpers. Works on bash 3.2 (macOS).
# Loaded by the first prompt (play.lua), so the system's own bashrc never runs.
unset HISTFILE
HISTCONTROL=
PS1='\[\033[38;5;222m\]${VIMSY_NAME}@vimsy\[\033[0m\]:\[\033[38;5;117m\]\w\[\033[0m\]\$ '
# What rm and mv may touch: the practice island, or the game's own folder a mission opens in (`own`).
__vimsy_root=$(builtin cd "${VIMSY_OWN:-$VIMSY_BOX}" 2>/dev/null && pwd -P)
__vimsy_isle="the practice island"
[ -z "$VIMSY_OWN" ] || __vimsy_isle="this folder"

# The standard tools, found even when a lesson about PATH has gone wrong.
__v() { command -p "$@"; }

# One line per command for the game to read: status, folder, command.
__vimsy_log() {
  local s=$? h
  h=$(HISTTIMEFORMAT= history 1)
  [ "$h" = "$__vimsy_last" ] && return
  __vimsy_last=$h
  printf '%s\t%s\t%s\n' "$s" "$PWD" "$(printf '%s' "$h" | __v sed 's/^ *[0-9]* *//' | __v tr '\n\t' '  ')" >> "$VIMSY_CTL/log"
}
export -n PROMPT_COMMAND
PROMPT_COMMAND=__vimsy_log

hint() {
  local n=0 total
  [ -f "$VIMSY_CTL/hintn" ] && n=$(__v cat "$VIMSY_CTL/hintn")
  total=$(__v wc -l < "$VIMSY_CTL/hints" | __v tr -d ' ')
  [ "$n" -lt "$total" ] && n=$((n + 1))
  echo "$n" > "$VIMSY_CTL/hintn"
  printf '\033[38;5;222m%s\033[0m\n' "$(__v sed -n "${n}p" "$VIMSY_CTL/hints" | __v fold -s -w 76)"
}

answer() {
  local a
  a=$(printf '%s' "$*" | __v tr 'A-Z' 'a-z')
  if [ -z "$a" ]; then
    echo "Type your answer after the word, like: answer 42"
  elif __v grep -qxF "$(printf '%s' "$a" | __v cksum)" "$VIMSY_CTL/expect"; then
    printf '%s\n' "$a" >> "$VIMSY_CTL/answers"
    printf '\033[38;5;149mYes! That is it.\033[0m\n'
  else
    printf '\033[38;5;210mNot quite. Look again.\033[0m\n'
  fi
}

# Hands the player's public ssh key to the Lighthouse (tunnel.py).
sendkey() { python3 "${VIMSY_RC%/shell/rc.bash}/tunnel.py" key; }

# What the Lighthouse does for a git repository of the player's own (lighthouse.py).
lighthouse() { python3 "${VIMSY_RC%/shell/rc.bash}/lighthouse.py" "$@"; }

# The game is running already: from in here only its module checker can be asked for.
vimsy() {
  if [ "$1" = check ]; then "$VIMSY_ROOT/bin/vimsy" "$@"; else echo "You are inside Vimsy already. In here it does one thing: vimsy check <folder>"; fi
}

# vim, vi and nvim all open the Neovim the game runs in.
if [ -x "$VIMSY_NVIM" ]; then
  nvim() { "$VIMSY_NVIM" "$@"; }
  vim() { "$VIMSY_NVIM" "$@"; }
  vi() { "$VIMSY_NVIM" "$@"; }
  # git runs its editor through a shell, hence the quotes inside.
  export EDITOR="$VIMSY_NVIM" VISUAL="$VIMSY_NVIM" GIT_EDITOR="\"$VIMSY_NVIM\""
fi

# Whatever was left running in the background stops with the shell.
trap 'kill $(jobs -p) 2>/dev/null' EXIT

if ls --color=auto / >/dev/null 2>&1; then alias ls='ls --color=auto -F'; else alias ls='ls -GF'; fi

# On the practice island nothing outside it can be deleted or moved.
if [ -z "$VIMSY_FREE" ]; then
  __vimsy_safe() { # the command, then what it was given
    local cmd=$1 a d r
    shift
    [ -n "$__vimsy_root" ] || return 1
    case $(pwd -P) in
      "$__vimsy_root" | "$__vimsy_root"/*) ;;
      *)
        if [ "$HOME" = "$VIMSY_BOX" ]; then echo "Not out here: this is the real computer. Go back with: cd" >&2
        else echo "Not in this mission: these are your real files." >&2; fi
        return 1 ;;
    esac
    for a in "$@"; do
      case $a in
        -t | --target*) echo "Only inside $__vimsy_isle, please: $a" >&2; return 1 ;;
        -*) continue ;;
      esac
      # Where it really is: the folder itself, or the folder a file is in. Nothing there: the command says so.
      if [ -d "$a" ]; then d=$a; else case $a in */*) d=${a%/*} ;; *) d=. ;; esac; fi
      r=$(builtin cd -- "${d:-/}" 2>/dev/null && pwd -P) || continue
      case $r in
        "$__vimsy_root")
          if [ "$cmd" != mv ] && [ -d "$a" ]; then echo "That is all of $__vimsy_isle! Pick something inside it." >&2; return 1; fi ;;
        "$__vimsy_root"/*) ;;
        *) echo "Only inside $__vimsy_isle, please: $a" >&2; return 1 ;;
      esac
    done
  }
  rm() { __vimsy_safe rm "$@" && command rm "$@"; }
  mv() { __vimsy_safe mv "$@" && command mv "$@"; }
  rmdir() { __vimsy_safe rmdir "$@" && command rmdir "$@"; }
  sudo() { echo "No sudo needed here."; }
fi
