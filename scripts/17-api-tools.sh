#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header api-tools "Installing checksum-verified Bruno release"
if ! is_skipped bruno; then
  version="3.4.2"
  asset="bruno_${version}_amd64_linux.deb"
  url="https://github.com/usebruno/bruno/releases/download/v${version}/${asset}"
  checksum="801a05d9caf5c1329705515e93a43b411117d9eb04f87cb7878080ced11da47a"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    download_file "$url" "<temporary-file>/$asset" "$checksum"
    printf '[dry-run] sudo apt-get install verified Bruno deb\n'
  elif ! command_exists bruno; then
    temp_dir="$(mktemp -d)"
    trap 'rm -rf -- "$temp_dir"' EXIT
    download_file "$url" "$temp_dir/$asset" "$checksum"
    run_as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "$temp_dir/$asset"
    state_record_installed "apt"$'\t'"${DB_CURRENT_MODULE:-api-tools}"$'\t'"bruno"
    state_record_version bruno "$version"
  fi
fi
if ! is_skipped postman && [[ "${DEVELOPER_BOOTSTRAP_POSTMAN:-0}" == "1" ]] && [[ "${DB_DISABLE_SNAP:-0}" != "1" ]]; then
  if command_exists snap; then
    run_as_root snap install postman
    state_record_installed "snap"$'\t'"${DB_CURRENT_MODULE:-api-tools}"$'\t'"postman"
  else state_manual_action "Snap is unavailable; Postman was not installed"; fi
fi
[[ "${DB_DISABLE_SNAP:-0}" != "1" ]] || state_manual_action "Postman Snap was disabled by CLI policy"
