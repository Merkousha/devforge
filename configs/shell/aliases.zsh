if command -v eza >/dev/null 2>&1; then
  alias ls='eza --group-directories-first'
  alias ll='eza -lah --group-directories-first --git'
else
  alias ll='ls -lah'
fi
command -v bat >/dev/null 2>&1 && alias cat='bat --paging=never'
command -v batcat >/dev/null 2>&1 && ! command -v bat >/dev/null 2>&1 && alias cat='batcat --paging=never'
alias gs='git status --short --branch'
alias dc='docker compose'
alias apt-update='sudo apt update'
alias sstatus='systemctl status'
alias ports='ss -tulpn'
alias processes='ps auxf'

