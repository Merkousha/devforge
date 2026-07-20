#!/usr/bin/env bash
set -Eeuo pipefail

: "${DB_VERBOSE:=0}"
: "${DB_LOG_FILE:=}"

_db_log() {
  local level="$1"
  shift
  local timestamp message
  timestamp="$(date -u +'%Y-%m-%dT%H:%M:%SZ')"
  message="[$timestamp] [$level] $*"
  printf '%s\n' "$message" >&2
  if [[ -n "$DB_LOG_FILE" ]]; then
    mkdir -p "$(dirname "$DB_LOG_FILE")"
    printf '%s\n' "$message" >>"$DB_LOG_FILE"
  fi
}

log_debug() { [[ "$DB_VERBOSE" == "1" ]] && _db_log DEBUG "$*" || true; }
log_info() { _db_log INFO "$*"; }
log_warn() { _db_log WARN "$*"; }
log_error() { _db_log ERROR "$*"; }
die() {
  log_error "$*"
  return 1
}

db_err_trap() {
  local exit_code="$1" line_number="$2" failed_command="$3" script_name="$4"
  trap - ERR
  log_error "script=${script_name} line=${line_number} exit=${exit_code} command=${failed_command}"
  return "$exit_code"
}

install_err_trap() {
  trap 'db_err_trap "$?" "$LINENO" "$BASH_COMMAND" "${BASH_SOURCE[0]:-$0}"' ERR
}
