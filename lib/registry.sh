#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/utils.sh
source "$DB_ROOT/lib/utils.sh"

DB_METADATA_FIELDS="id name category description version_strategy supported_ubuntu architectures dependencies optional_dependencies conflicts aliases install_handler verify_handler update_handler uninstall_handler requires_sudo requires_logout requires_reboot interactive source_type source signing_method checksum_policy update_mechanism uninstall_method support_status license_notes files_modified estimated_download_mb application commands packages artifact authorization_notice"
DB_REQUIRED_METADATA_FIELDS="id name category description install_handler verify_handler update_handler uninstall_handler source_type source"

declare -gA DB_META=()
declare -gA DB_MODULE_PATH=()
declare -gA DB_MODULE_ORIGIN=()
declare -gA DB_ALIAS=()
declare -gA DB_PLUGIN_NAME=()
declare -ga DB_MODULE_IDS=()

trim_value() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

metadata_field_allowed() { [[ " $DB_METADATA_FIELDS " == *" $1 "* ]]; }
metadata_value() { printf '%s' "${DB_META["$1|$2"]:-}"; }

validate_module_id() {
  [[ "$1" =~ ^[a-z0-9][a-z0-9-]*(/[a-z0-9][a-z0-9-]*)*$ ]]
}

validate_metadata_file() {
  local file="$1" expected_origin="$2" plugin_name="${3:-}" line key value id="" field
  local -A parsed=()
  local line_number=0
  while IFS= read -r line || [[ -n "$line" ]]; do
    ((line_number += 1))
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -n "$line" && "${line:0:1}" != "#" ]] || continue
    [[ "$line" == *=* ]] || die "$file:$line_number: expected key=value"
    key="${line%%=*}"
    key="${key#"${key%%[![:space:]]*}"}"
    key="${key%"${key##*[![:space:]]}"}"
    value="${line#*=}"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    metadata_field_allowed "$key" || die "$file:$line_number: unknown metadata field '$key'"
    [[ -z "${parsed[$key]+x}" ]] || die "$file:$line_number: duplicate metadata field '$key'"
    [[ "$value" != *$'\r'* && "$value" != *$'\t'* ]] || die "$file:$line_number: control characters are not allowed"
    parsed["$key"]="$value"
  done <"$file"
  : "${parsed[version_strategy]:=rolling}"
  : "${parsed[supported_ubuntu]:=24.04,26.04}"
  : "${parsed[architectures]:=amd64}"
  : "${parsed[requires_sudo]:=false}"
  : "${parsed[requires_logout]:=false}"
  : "${parsed[requires_reboot]:=false}"
  : "${parsed[interactive]:=false}"
  : "${parsed[signing_method]:=upstream-or-distribution-signing}"
  : "${parsed[checksum_policy]:=verified-by-declared-package-source}"
  : "${parsed[update_mechanism]:=repeat-install-handler}"
  : "${parsed[uninstall_method]:=tracked-artifact-removal}"
  : "${parsed[support_status]:=supported}"
  : "${parsed[license_notes]:=See upstream project and package metadata}"
  for field in $DB_REQUIRED_METADATA_FIELDS; do
    [[ -n "${parsed[$field]:-}" ]] || die "$file: required metadata field '$field' is missing"
  done
  id="${parsed[id]}"
  validate_module_id "$id" || die "$file: invalid module id '$id'"
  [[ "${parsed[category]}" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "$file: invalid category"
  [[ "${parsed[supported_ubuntu]}" =~ ^(24\.04|26\.04|24\.04,26\.04)$ ]] || die "$file: invalid supported_ubuntu"
  [[ "${parsed[architectures]}" =~ ^[a-z0-9,-]+$ ]] || die "$file: invalid architectures"
  for field in requires_sudo requires_logout requires_reboot interactive; do
    [[ "${parsed[$field]}" =~ ^(true|false)$ ]] || die "$file: $field must be true or false"
  done
  for field in install_handler verify_handler update_handler uninstall_handler; do
    [[ "${parsed[$field]}" =~ ^(builtin:(noop|verify|apt|go|cargo|npm|codex|ollama|manual|legacy|remove)|plugin:[A-Za-z0-9._/-]+)$ ]] || die "$file: invalid $field"
    if [[ "$expected_origin" == core ]]; then
      [[ "${parsed[$field]}" == builtin:* ]] || die "$file: core modules cannot use plugin handlers"
    else
      [[ "${parsed[$field]}" == plugin:* ]] || die "$file: plugins cannot invoke built-in handlers"
      local relative_handler="${parsed[$field]#plugin:}"
      [[ "$relative_handler" != /* && "$relative_handler" != *..* ]] || die "$file: unsafe plugin handler path"
      [[ -f "$(dirname "$file")/$relative_handler" ]] || die "$file: missing plugin handler '$relative_handler'"
    fi
  done
  [[ -z "${DB_MODULE_PATH[$id]+x}" ]] || die "Module ID collision: $id ($file conflicts with ${DB_MODULE_PATH[$id]})"
  DB_MODULE_IDS+=("$id")
  DB_MODULE_PATH["$id"]="$(dirname "$file")"
  DB_MODULE_ORIGIN["$id"]="$expected_origin"
  DB_PLUGIN_NAME["$id"]="$plugin_name"
  for field in $DB_METADATA_FIELDS; do DB_META["$id|$field"]="${parsed[$field]:-}"; done
}

register_aliases() {
  local id aliases alias
  for id in "${DB_MODULE_IDS[@]}"; do
    aliases="$(metadata_value "$id" aliases)"
    IFS=',' read -r -a alias_items <<<"$aliases"
    for alias in "${alias_items[@]}"; do
      alias="$(trim_value "$alias")"
      [[ -n "$alias" ]] || continue
      validate_module_id "$alias" || die "Module $id has invalid alias '$alias'"
      [[ -z "${DB_MODULE_PATH[$alias]+x}" ]] || die "Alias '$alias' conflicts with core module '$alias'"
      [[ -z "${DB_ALIAS[$alias]+x}" || "${DB_ALIAS[$alias]}" == "$id" ]] || die "Duplicate alias '$alias'"
      DB_ALIAS["$alias"]="$id"
    done
  done
}

plugin_is_enabled() {
  local name="$1" enabled_file="${XDG_CONFIG_HOME:-$HOME/.config}/developer-bootstrap/plugins.enabled"
  [[ -f "$enabled_file" ]] && grep -Fxq -- "$name" "$enabled_file"
}

discover_plugin_root() {
  local base="$1" plugin_dir name metadata
  [[ -d "$base" ]] || return 0
  while IFS= read -r -d '' plugin_dir; do
    name="$(basename "$plugin_dir")"
    [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || continue
    plugin_is_enabled "$name" || continue
    while IFS= read -r -d '' metadata; do
      validate_metadata_file "$metadata" plugin "$name"
    done < <(find "$plugin_dir/modules" -type f -name module.conf -print0 2>/dev/null | sort -z)
  done < <(find "$base" -mindepth 1 -maxdepth 1 -type d -print0 | sort -z)
}

registry_load() {
  local metadata modules_dir="${DB_MODULES_DIR:-$DB_ROOT/modules}"
  DB_META=()
  DB_MODULE_PATH=()
  # Read by the CLI and handler libraries after registry_load returns.
  # shellcheck disable=SC2034
  DB_MODULE_ORIGIN=()
  DB_ALIAS=()
  # shellcheck disable=SC2034
  DB_PLUGIN_NAME=()
  DB_MODULE_IDS=()
  while IFS= read -r -d '' metadata; do
    validate_metadata_file "$metadata" core
  done < <(find "$modules_dir" -type f -name module.conf -print0 2>/dev/null | sort -z)
  ((${#DB_MODULE_IDS[@]})) || die "No modules found under $modules_dir"
  if [[ "${DB_DISABLE_PLUGINS:-0}" != "1" ]]; then
    discover_plugin_root "${XDG_CONFIG_HOME:-$HOME/.config}/developer-bootstrap/plugins"
    discover_plugin_root "${XDG_DATA_HOME:-$HOME/.local/share}/developer-bootstrap/plugins"
  fi
  register_aliases
}

registry_resolve() {
  local requested="$1"
  if [[ -n "${DB_MODULE_PATH[$requested]+x}" ]]; then
    printf '%s' "$requested"
  elif [[ -n "${DB_ALIAS[$requested]+x}" ]]; then
    printf '%s' "${DB_ALIAS[$requested]}"
  else
    return 1
  fi
}

profile_module_ids() {
  local profile="$1" file line value
  file="$DB_ROOT/profiles/$profile.conf"
  [[ "$profile" =~ ^[a-z0-9][a-z0-9-]*$ && -r "$file" ]] || die "Profile not found: $profile"
  line="$(sed -E '/^[[:space:]]*(#|$)/d' "$file")"
  [[ "$line" =~ ^MODULES=\"([a-z0-9/_ -]+)\"$ ]] || die "Invalid profile format: $file"
  value="${BASH_REMATCH[1]}"
  printf '%s' "$value"
}

install_err_trap
