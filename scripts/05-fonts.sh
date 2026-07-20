#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header fonts "Installing JetBrains Mono Nerd Font in user space"
font_dir="$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
if find "$font_dir" -type f -name '*.ttf' -print -quit 2>/dev/null | grep -q .; then
  log_info "JetBrains Mono Nerd Font is already installed"
  exit 0
fi
version="${DEVELOPER_BOOTSTRAP_NERD_FONT_VERSION:-3.4.0}"
url="https://github.com/ryanoasis/nerd-fonts/releases/download/v${version}/JetBrainsMono.zip"
if [[ "$DB_DRY_RUN" == "1" ]]; then
  download_file "$url" "$font_dir/JetBrainsMono.zip"
  printf '[dry-run] unzip font archive into %s and refresh font cache\n' "$font_dir"
  exit 0
fi
temp_dir="$(mktemp -d)"
trap 'rm -rf -- "$temp_dir"' EXIT
download_file "$url" "$temp_dir/font.zip" "${DEVELOPER_BOOTSTRAP_NERD_FONT_SHA256:-}"
mkdir -p "$font_dir"
unzip -q "$temp_dir/font.zip" '*.ttf' -d "$font_dir"
fc-cache -f "$font_dir"
state_record_installed "directory"$'\t'"${DB_CURRENT_MODULE:-fonts}"$'\t'"$font_dir"
state_record_version nerd-fonts-jetbrains-mono "$version"
