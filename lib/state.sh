#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/utils.sh
source "$DB_ROOT/lib/utils.sh"

: "${DB_STATE_DIR:=${XDG_STATE_HOME:-$HOME/.local/state}/developer-bootstrap}"
DB_STATE_SCHEMA_VERSION=2

state_migrate() {
  local current=0 legacy module canonical
  [[ -f "$DB_STATE_DIR/schema-version" ]] && current="$(cat "$DB_STATE_DIR/schema-version")"
  [[ "$current" =~ ^[0-9]+$ ]] || die "Invalid state schema version: $current"
  ((current <= DB_STATE_SCHEMA_VERSION)) || die "State schema $current is newer than this program supports"
  if ((current < 2)); then
    if [[ -s "$DB_STATE_DIR/completed" ]]; then
      cp -- "$DB_STATE_DIR/completed" "$DB_STATE_DIR/legacy-completed"
      while IFS= read -r legacy; do
        case "$legacy" in
          docker) canonical=containers/docker ;;
          editors) canonical=editors/vscode ;;
          language-manager) canonical=languages/mise ;;
          security-tools) canonical=security/toolkit ;;
          ai-tools) canonical=ai/toolkit ;;
          *) canonical="$legacy" ;;
        esac
        [[ "$canonical" == "$legacy" ]] || state_add_unique "$DB_STATE_DIR/completed" "$canonical"
      done <"$DB_STATE_DIR/legacy-completed"
    fi
    printf '%s' "$DB_STATE_SCHEMA_VERSION" >"$DB_STATE_DIR/schema-version"
    printf '%s\t%s\t%s\n' "$(date -u +'%Y-%m-%dT%H:%M:%SZ')" migrated "schema:$current->$DB_STATE_SCHEMA_VERSION" >>"$DB_STATE_DIR/events.tsv"
  fi
}

state_init() {
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    log_debug "Dry-run state is ephemeral"
    return 0
  fi
  mkdir -p "$DB_STATE_DIR" "$DB_STATE_DIR/backups" "$DB_STATE_DIR/gnome"
  chmod 700 "$DB_STATE_DIR"
  DB_LOG_FILE="$DB_STATE_DIR/bootstrap.log"
  export DB_LOG_FILE
  touch "$DB_STATE_DIR/completed" "$DB_STATE_DIR/failed" "$DB_STATE_DIR/skipped" "$DB_STATE_DIR/removed" \
    "$DB_STATE_DIR/installed.tsv" "$DB_STATE_DIR/backups.tsv" \
    "$DB_STATE_DIR/configs.tsv" "$DB_STATE_DIR/repositories.tsv" \
    "$DB_STATE_DIR/versions.tsv" \
    "$DB_STATE_DIR/manual-actions" "$DB_STATE_DIR/events.tsv"
  state_migrate
  find "$DB_STATE_DIR" -maxdepth 1 -type f -exec chmod 600 {} +
}

state_has() {
  local kind="$1" value="$2"
  [[ -f "$DB_STATE_DIR/$kind" ]] && grep -Fxq -- "$value" "$DB_STATE_DIR/$kind"
}

state_add_unique() {
  local file="$1" value="$2"
  [[ "$DB_DRY_RUN" == "1" ]] && return 0
  mkdir -p "$(dirname "$file")"
  touch "$file"
  grep -Fxq -- "$value" "$file" 2>/dev/null || printf '%s\n' "$value" >>"$file"
}

state_mark() {
  local kind="$1" module="$2"
  local status_file temporary
  if [[ "$DB_DRY_RUN" != "1" ]]; then
    for status_file in completed failed skipped removed; do
      temporary="$DB_STATE_DIR/$status_file.tmp"
      grep -Fvx -- "$module" "$DB_STATE_DIR/$status_file" >"$temporary" || true
      mv -- "$temporary" "$DB_STATE_DIR/$status_file"
    done
  fi
  state_add_unique "$DB_STATE_DIR/$kind" "$module"
  [[ "$DB_DRY_RUN" == "1" ]] || printf '%s\t%s\t%s\n' "$(date -u +'%Y-%m-%dT%H:%M:%SZ')" "$kind" "$module" >>"$DB_STATE_DIR/events.tsv"
}

state_module_is_installed() {
  local module="$1" legacy=""
  case "$module" in
    containers/docker) legacy=docker ;;
    editors/vscode) legacy=editors ;;
    languages/mise) legacy=language-manager ;;
    security/toolkit) legacy=security-tools ;;
    ai/toolkit) legacy=ai-tools ;;
  esac
  if state_has completed "$module" && ! state_has removed "$module"; then return 0; fi
  [[ -n "$legacy" ]] && state_has completed "$legacy" && ! state_has removed "$module"
}

state_record_installed() { state_add_unique "$DB_STATE_DIR/installed.tsv" "$1"; }
state_record_backup() { state_add_unique "$DB_STATE_DIR/backups.tsv" "$1"; }
state_record_config() { state_add_unique "$DB_STATE_DIR/configs.tsv" "$1"; }
state_record_repository() { state_add_unique "$DB_STATE_DIR/repositories.tsv" "$1"; }
state_manual_action() { state_add_unique "$DB_STATE_DIR/manual-actions" "$1"; }

state_record_version() {
  local name="$1" version="$2" temporary
  [[ "$DB_DRY_RUN" == "1" ]] && return 0
  version="${version//$'\t'/ }"
  version="${version//$'\n'/ }"
  temporary="$DB_STATE_DIR/versions.tsv.tmp"
  awk -F '\t' -v name="$name" '$1 != name' "$DB_STATE_DIR/versions.tsv" >"$temporary" || true
  printf '%s\t%s\n' "$name" "$version" >>"$temporary"
  mv -- "$temporary" "$DB_STATE_DIR/versions.tsv"
}

state_set() {
  local key="$1" value="$2"
  [[ "$DB_DRY_RUN" == "1" ]] && return 0
  printf '%s' "$value" >"$DB_STATE_DIR/$key"
}

state_get() {
  local key="$1"
  [[ -f "$DB_STATE_DIR/$key" ]] && cat "$DB_STATE_DIR/$key"
}

install_err_trap
