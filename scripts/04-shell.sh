#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header shell "Installing a lightweight Zsh, Starship, zoxide, fzf, and tmux environment"
apt_install zsh starship zoxide fzf tmux
install_config "$DB_ROOT/configs/shell/zshrc" "$HOME/.zshrc"
install_config "$DB_ROOT/configs/shell/aliases.zsh" "$HOME/.config/developer-bootstrap/aliases.zsh"
install_config "$DB_ROOT/configs/shell/functions.zsh" "$HOME/.config/developer-bootstrap/functions.zsh"
install_config "$DB_ROOT/configs/starship/starship.toml" "$HOME/.config/starship.toml"
install_config "$DB_ROOT/configs/tmux/tmux.conf" "$HOME/.config/tmux/tmux.conf"
if ! is_skipped oh-my-zsh && [[ "${DEVELOPER_BOOTSTRAP_OH_MY_ZSH:-0}" == "1" ]]; then
  if [[ -d "$HOME/.oh-my-zsh" ]]; then
    log_info "Preserving existing Oh My Zsh installation"
  else
    run git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
    [[ "$DB_DRY_RUN" == "1" ]] || state_record_installed "directory"$'\t'"${DB_CURRENT_MODULE:-shell}"$'\t'"$HOME/.oh-my-zsh"
  fi
fi
if [[ "${DEVELOPER_BOOTSTRAP_CHANGE_SHELL:-0}" == "1" ]]; then
  confirm "Change the default shell to zsh?" no && run chsh -s "$(command -v zsh)" "$USER"
else
  state_manual_action "Run 'chsh -s \$(command -v zsh)' if you want Zsh as the default shell"
fi
