#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/state.sh
source "$DB_ROOT/lib/state.sh"
# shellcheck source=lib/download.sh
source "$DB_ROOT/lib/download.sh"

apt_is_installed() { dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null | grep -q '^installed$'; }

apt_update() { run_as_root env DEBIAN_FRONTEND=noninteractive apt-get update; }

apt_install() {
  local missing=() package status=0
  for package in "$@"; do
    if ! apt_is_installed "$package"; then missing+=("$package"); fi
  done
  ((${#missing[@]})) || {
    log_info "APT packages already installed: $*"
    return 0
  }
  if run_as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${missing[@]}"; then
    status=0
  else
    status=$?
  fi
  for package in "${missing[@]}"; do
    if [[ "$DB_DRY_RUN" == "1" ]] || apt_is_installed "$package"; then
      state_record_installed "apt"$'\t'"${DB_CURRENT_MODULE:-unknown}"$'\t'"$package"
      [[ "$DB_DRY_RUN" == "1" ]] || state_record_version "apt:$package" "$(dpkg-query -W -f='${Version}' "$package")"
    fi
  done
  return "$status"
}

apt_add_deb822_repository() {
  local name="$1" key_url="$2" keyring="$3" source_content="$4"
  local source_file="/etc/apt/sources.list.d/$name.sources" temp_dir raw_key rendered
  local source_status=created key_status=created
  rendered="${source_content//__KEYRING__/$keyring}"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    printf '[dry-run] add signed APT repository %s (%s)\n' "$name" "$key_url"
    return 0
  fi
  temp_dir="$(mktemp -d)"
  trap 'rm -rf -- "$temp_dir"' RETURN
  printf '%s\n' "$rendered" >"$temp_dir/source"
  if [[ -e "$source_file" ]]; then
    if cmp -s "$temp_dir/source" "$source_file"; then
      source_status=existing
    else
      diff -u -- "$source_file" "$temp_dir/source" >&2 || true
      if [[ "$DB_NON_INTERACTIVE" == "1" ]] || ! confirm "Back up and replace conflicting $source_file?" no; then
        state_manual_action "Resolve the conflicting repository definition at $source_file"
        die "Refusing to overwrite an existing repository definition"
      fi
      backup_file "$source_file"
      source_status=replaced
    fi
  fi
  if [[ -e "$keyring" ]]; then
    if [[ "$source_status" == "existing" ]]; then
      log_info "APT repository already configured: $name"
      trap - RETURN
      rm -rf -- "$temp_dir"
      return 0
    fi
    if [[ "$DB_NON_INTERACTIVE" == "1" ]] || ! confirm "Back up and replace existing keyring $keyring?" no; then
      state_manual_action "Resolve the conflicting repository keyring at $keyring"
      die "Refusing to overwrite an existing repository keyring"
    fi
    backup_file "$keyring"
    key_status=replaced
  fi
  raw_key="$temp_dir/key"
  download_file "$key_url" "$raw_key"
  if file "$raw_key" | grep -qi 'pgp public key'; then
    gpg --dearmor --yes --output "$temp_dir/keyring.gpg" "$raw_key"
  else
    cp -- "$raw_key" "$temp_dir/keyring.gpg"
  fi
  run_as_root install -D -m 0644 "$temp_dir/keyring.gpg" "$keyring"
  [[ "$source_status" == "existing" ]] || run_as_root install -D -m 0644 "$temp_dir/source" "$source_file"
  state_record_repository "${DB_CURRENT_MODULE:-unknown}"$'\t'"$name"$'\t'"$source_file"$'\t'"$keyring"$'\t'"$source_status"$'\t'"$key_status"
  trap - RETURN
  rm -rf -- "$temp_dir"
}

install_err_trap
