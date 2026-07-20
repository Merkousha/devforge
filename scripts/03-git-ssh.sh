#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header git-ssh "Configuring Git defaults and SSH directory permissions"
apt_install git git-lfs openssh-client
run mkdir -p "$HOME/.ssh" "$HOME/.config/developer-bootstrap"
run chmod 700 "$HOME/.ssh"
install_config "$DB_ROOT/configs/git/gitconfig" "$HOME/.config/developer-bootstrap/gitconfig"

if [[ -f "$HOME/.gitconfig" ]] && ! grep -Fq '.config/developer-bootstrap/gitconfig' "$HOME/.gitconfig"; then
  if [[ "$DB_NON_INTERACTIVE" == "1" ]]; then
    state_manual_action "Add [include] path = ~/.config/developer-bootstrap/gitconfig to ~/.gitconfig"
  elif confirm "Back up ~/.gitconfig and include developer-bootstrap Git defaults?" no; then
    backup_file "$HOME/.gitconfig"
    run git config --global --add include.path "$HOME/.config/developer-bootstrap/gitconfig"
  fi
elif [[ ! -e "$HOME/.gitconfig" ]]; then
  run git config --global --add include.path "$HOME/.config/developer-bootstrap/gitconfig"
fi

git_name="${DEVELOPER_BOOTSTRAP_GIT_NAME:-}"
git_email="${DEVELOPER_BOOTSTRAP_GIT_EMAIL:-}"
if [[ "$DB_NON_INTERACTIVE" != "1" ]] && [[ -z "$git_name" ]]; then read -r -p 'Git user name (blank to skip): ' git_name; fi
if [[ "$DB_NON_INTERACTIVE" != "1" ]] && [[ -z "$git_email" ]]; then read -r -p 'Git email (blank to skip): ' git_email; fi
[[ -z "$git_name" ]] || run git config --global user.name "$git_name"
[[ -z "$git_email" ]] || run git config --global user.email "$git_email"
if is_skipped ssh-key; then
  :
elif [[ "${DEVELOPER_BOOTSTRAP_GENERATE_SSH_KEY:-0}" == "1" ]] && [[ ! -e "$HOME/.ssh/id_ed25519" ]]; then
  run ssh-keygen -t ed25519 -a 64 -f "$HOME/.ssh/id_ed25519" -C "${git_email:-developer-bootstrap}"
fi
if [[ "$DB_DRY_RUN" == "1" ]]; then
  printf '[dry-run] verify private SSH key permissions under %s\n' "$HOME/.ssh"
else
  find "$HOME/.ssh" -maxdepth 1 -type f -name 'id_*' ! -name '*.pub' -exec chmod 600 {} + 2>/dev/null || true
fi
