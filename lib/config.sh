#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/state.sh
source "$DB_ROOT/lib/state.sh"

backup_file() {
  local target="$1" stamp backup
  [[ -e "$target" || -L "$target" ]] || return 0
  stamp="$(date -u +'%Y%m%dT%H%M%SZ')"
  backup="$DB_STATE_DIR/backups/${target#/}.$stamp"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    printf '[dry-run] backup %s -> %s\n' "$target" "$backup"
  else
    mkdir -p "$(dirname "$backup")"
    if [[ "$target" == "$HOME/"* ]]; then
      cp -a -- "$target" "$backup"
    else
      cp --preserve=mode,timestamps -- "$target" "$backup"
    fi
    state_record_backup "${DB_CURRENT_MODULE:-unknown}"$'\t'"$target"$'\t'"$backup"
  fi
}

install_config() {
  local source_file="$1" target="$2" mode="${3:-0644}" alternative disposition=created checksum
  [[ -f "$source_file" ]] || die "Configuration template not found: $source_file"
  if [[ -f "$target" ]] && cmp -s "$source_file" "$target"; then
    log_info "Configuration already current: $target"
    return 0
  fi
  if [[ -e "$target" || -L "$target" ]]; then
    disposition=replaced
    log_info "Planned configuration change for $target:"
    diff -u -- "$target" "$source_file" >&2 || true
    if [[ "$DB_NON_INTERACTIVE" == "1" ]]; then
      alternative="$target.developer-bootstrap.new"
      log_warn "Preserving existing file; writing generated alternative: $alternative"
      run install -D -m "$mode" "$source_file" "$alternative"
      if [[ "$DB_DRY_RUN" != "1" ]]; then
        checksum="$(sha256sum "$source_file" | awk '{print $1}')"
        state_record_config "${DB_CURRENT_MODULE:-unknown}"$'\t'"$alternative"$'\t'"candidate"$'\t'"$checksum"
      fi
      state_manual_action "Review and merge $alternative into $target"
      return 0
    fi
    confirm "Back up and replace $target?" no || {
      log_info "Preserved $target"
      return 0
    }
    backup_file "$target"
  fi
  run install -D -m "$mode" "$source_file" "$target"
  if [[ "$DB_DRY_RUN" != "1" ]]; then
    checksum="$(sha256sum "$source_file" | awk '{print $1}')"
    state_record_config "${DB_CURRENT_MODULE:-unknown}"$'\t'"$target"$'\t'"$disposition"$'\t'"$checksum"
  fi
}

merge_json_additive() {
  local additions="$1" target="$2" temp_dir merged
  [[ -f "$additions" ]] || die "JSON additions not found: $additions"
  if [[ ! -e "$target" ]]; then
    install_config "$additions" "$target"
    return 0
  fi
  command_exists jq || die "jq is required for safe JSON configuration merging"
  jq -e 'type == "object"' "$additions" >/dev/null || die "JSON additions must be an object: $additions"
  jq -e 'type == "object"' "$target" >/dev/null || {
    state_manual_action "Repair invalid JSON in $target before additive merge"
    die "Refusing to merge into invalid JSON: $target"
  }
  temp_dir="$(mktemp -d)"
  trap 'rm -rf -- "$temp_dir"' RETURN
  merged="$temp_dir/merged.json"
  jq -S -s '.[0] as $base | .[1] as $add | $base + ($add | with_entries(select(.key as $key | ($base | has($key)) | not)))' "$target" "$additions" >"$merged"
  install_config "$merged" "$target"
  trap - RETURN
  rm -rf -- "$temp_dir"
}

ensure_local_symlink() {
  local source_name="$1" link_name="$2" source_path target
  target="$HOME/.local/bin/$link_name"
  command_exists "$link_name" && return 0
  source_path="$(command -v "$source_name" 2>/dev/null || true)"
  [[ -n "$source_path" ]] || return 0
  if [[ -e "$target" && ! -L "$target" ]]; then
    log_warn "Not replacing existing $target"
    return 0
  fi
  run mkdir -p "$HOME/.local/bin"
  run ln -sfn "$source_path" "$target"
  state_record_installed "symlink"$'\t'"${DB_CURRENT_MODULE:-unknown}"$'\t'"$target"
}

install_err_trap
