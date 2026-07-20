#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header productivity "Installing optional desktop productivity tools"
apt_install flameshot gnome-tweaks gnome-shell-extension-manager
if [[ "${DB_DISABLE_SNAP:-0}" == "1" ]]; then
  state_manual_action "Snap applications were disabled by CLI policy; existing Snap was preserved"
elif command_exists snap; then
  if ! is_skipped obsidian && confirm "Install the official Obsidian snap?" no; then
    run_as_root snap install obsidian --classic
    state_record_installed "snap"$'\t'"${DB_CURRENT_MODULE:-productivity}"$'\t'"obsidian"
  fi
  if ! is_skipped bitwarden && confirm "Install the Bitwarden snap?" no; then
    run_as_root snap install bitwarden
    state_record_installed "snap"$'\t'"${DB_CURRENT_MODULE:-productivity}"$'\t'"bitwarden"
  fi
else
  state_manual_action "Snap is unavailable; Obsidian and Bitwarden were not installed"
fi
if ! is_skipped hiddify; then
  state_manual_action "Hiddify is optional: install only a checksum-verified asset from https://github.com/hiddify/hiddify-app/releases; VPN configurations are never imported"
fi
