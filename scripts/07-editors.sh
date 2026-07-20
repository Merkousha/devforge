#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header editors "Installing Visual Studio Code from Microsoft's signed repository"
source_definition="Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64,armhf
Signed-By: __KEYRING__"
apt_add_deb822_repository vscode https://packages.microsoft.com/keys/microsoft.asc /etc/apt/keyrings/packages.microsoft.gpg "$source_definition"
apt_update
apt_install code
merge_json_additive "$DB_ROOT/configs/vscode/settings.json" "$HOME/.config/Code/User/settings.json"
if ! is_skipped vscode-extensions; then
  extension_groups="core${DB_WITH:+,${DB_WITH}}"
  if command_exists code; then
    IFS=',' read -r -a groups <<<"$extension_groups"
    for group in "${groups[@]}"; do
      [[ "$group" =~ ^[a-z0-9-]+$ ]] || die "Invalid VS Code extension group: $group"
      group_file="$DB_ROOT/configs/vscode/extensions.d/$group.txt"
      [[ -r "$group_file" ]] || die "Unknown VS Code extension group: $group"
      while IFS= read -r extension; do run code --install-extension "$extension" --force; done < <(manifest_lines "$group_file")
    done
  elif [[ "$DB_DRY_RUN" == "1" ]]; then
    printf '[dry-run] install VS Code extension groups: %s\n' "$extension_groups"
  else
    log_warn "VS Code CLI unavailable; extensions were not installed"
  fi
fi
if [[ "$DB_DRY_RUN" != "1" ]]; then
  jq -e . "$HOME/.config/Code/User/settings.json" >/dev/null || die "VS Code settings JSON is invalid"
  code --list-extensions >/dev/null || die "VS Code extension listing failed"
  if command_exists fc-match; then fc-match 'JetBrainsMono Nerd Font' >/dev/null || log_warn "Configured developer font is unavailable"; fi
fi
