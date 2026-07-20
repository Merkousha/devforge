#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/utils.sh
source "$DB_ROOT/lib/utils.sh"

verify_command() {
  local command_name="$1"
  if command_exists "$command_name"; then
    printf 'PASS  %s  %s\n' "$command_name" "$(command -v "$command_name")"
  else
    printf 'MISS  %s\n' "$command_name"
    return 1
  fi
}

command_version() {
  local command_name="$1" output
  command_exists "$command_name" || {
    printf 'not installed'
    return 0
  }
  case "$command_name" in
    ssh) output="$(ssh -V 2>&1 | head -n 1 || true)" ;;
    *) output="$("$command_name" --version 2>&1 | head -n 1 || true)" ;;
  esac
  printf '%s' "${output:-installed}"
}

redact() {
  sed -E \
    -e 's#(https?://)[^/@[:space:]]+:[^/@[:space:]]+@#\1[REDACTED]@#g' \
    -e 's#([?&](token|key|secret|auth|uuid)=)[^&[:space:]]+#\1[REDACTED]#Ig' \
    -e 's#(api[_-]?key|token|password|secret)[[:space:]]*[:=][[:space:]]*[^[:space:]]+#\1=[REDACTED]#Ig' \
    -e 's#(Bearer)[[:space:]]+[^[:space:]]+#\1 [REDACTED]#Ig' \
    -e 's#(Authorization:[[:space:]]*Bearer)[[:space:]]+[^[:space:]]+#\1 [REDACTED]#Ig' \
    -e 's#(--(token|password|secret|api-key))[[:space:]]+[^[:space:]]+#\1 [REDACTED]#Ig' \
    -e 's#("(api[_-]?key|token|password|secret)"[[:space:]]*:[[:space:]]*")[^"]*"#\1[REDACTED]"#Ig'
}

install_err_trap
