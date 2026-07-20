#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header python "Installing Python tooling without sudo pip"
apt_install python3 python3-dev pipx
mise_bin="$(command -v mise 2>/dev/null || printf '%s' "$HOME/.local/bin/mise")"
existing_python="$(command -v python 2>/dev/null || true)"
if [[ -n "$existing_python" && ("$existing_python" == "$HOME/.pyenv/"* || "$existing_python" == "$HOME/"*) && "$existing_python" != "$HOME/.local/share/mise/"* ]]; then
  log_warn "Healthy user-managed Python preserved at $existing_python; mise will not install a duplicate runtime"
  state_manual_action "Migrate pyenv or manual Python to mise only after reviewing project constraints"
elif [[ "$DB_DRY_RUN" == "1" || -x "$mise_bin" ]]; then
  run "$mise_bin" install python@latest
else
  die "mise is required for managed Python"
fi
if ! command_exists uv; then
  installer_url="https://astral.sh/uv/install.sh"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    download_file "$installer_url" "<temporary-file>/uv-install.sh"
    printf '[dry-run] review and execute uv installer with UV_NO_MODIFY_PATH=1\n'
  else
    temp_dir="$(mktemp -d)"
    trap 'rm -rf -- "$temp_dir"' EXIT
    download_file "$installer_url" "$temp_dir/uv-install.sh"
    log_info "Downloaded official uv installer from $installer_url"
    [[ "$DB_NON_INTERACTIVE" == "1" ]] || sed -n '1,120p' "$temp_dir/uv-install.sh"
    run env UV_NO_MODIFY_PATH=1 sh "$temp_dir/uv-install.sh"
  fi
fi
while IFS= read -r tool; do
  if [[ "$DB_DRY_RUN" == "1" ]] || ! pipx list --short 2>/dev/null | grep -Eq "^${tool}([[:space:]]|$)"; then run pipx install "$tool"; fi
done < <(manifest_lines "$DB_ROOT/manifests/pipx-tools.txt")
if [[ "$DB_DRY_RUN" != "1" ]]; then
  state_record_version python3 "$(python3 --version)"
  uv_bin="$(command -v uv 2>/dev/null || printf '%s' "$HOME/.local/bin/uv")"
  [[ -x "$uv_bin" ]] && state_record_version uv "$("$uv_bin" --version)"
  state_record_version pipx "$(pipx --version)"
fi
