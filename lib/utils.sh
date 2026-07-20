#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/logger.sh
source "$DB_ROOT/lib/logger.sh"

: "${DB_DRY_RUN:=0}"
: "${DB_NON_INTERACTIVE:=0}"

command_exists() { command -v "$1" >/dev/null 2>&1; }

require_non_root() {
  [[ "${EUID:-$(id -u)}" -ne 0 ]] || die "Run this project as a regular user; it invokes sudo only where needed."
}

shell_join() {
  local arg quoted output=""
  for arg in "$@"; do
    printf -v quoted '%q' "$arg"
    output+="${output:+ }$quoted"
  done
  printf '%s' "$output"
}

run() {
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    printf '[dry-run] %s\n' "$(shell_join "$@")"
    return 0
  fi
  log_debug "Running: $(shell_join "$@")"
  "$@"
}

run_as_root() {
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    printf '[dry-run] sudo %s\n' "$(shell_join "$@")"
    return 0
  fi
  command_exists sudo || die "sudo is required for this operation"
  sudo -- "$@"
}

confirm() {
  local prompt="$1" default="${2:-no}" reply
  if [[ "$DB_NON_INTERACTIVE" == "1" ]]; then
    [[ "$default" == "yes" ]]
    return
  fi
  if [[ "$default" == "yes" ]]; then
    read -r -p "$prompt [Y/n] " reply
    [[ ! "$reply" =~ ^[Nn]$ ]]
  else
    read -r -p "$prompt [y/N] " reply
    [[ "$reply" =~ ^[Yy]$ ]]
  fi
}

csv_contains() {
  local csv=",${1// /}," needle="$2"
  [[ "$csv" == *",$needle,"* ]]
}

safe_mkdir() { run mkdir -p -- "$1"; }

install_err_trap
