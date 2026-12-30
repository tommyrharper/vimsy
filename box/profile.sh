# A prompt that says where you are: not at home.
[ -n "$BASH_VERSION" ] && PS1='\[\033[38;5;215m\]\u@lighthouse\[\033[0m\]:\[\033[38;5;117m\]\w\[\033[0m\]\$ '
export EDITOR=nvim PAGER=less LANG=C.UTF-8
alias ls='ls --color=auto -F'
# The game listens at home only.
answer() { echo "The game cannot hear you from here. Sail home first:  exit"; }
hint() { answer; }
