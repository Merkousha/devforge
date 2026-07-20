#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/registry.sh
source "$DB_ROOT/lib/registry.sh"

declare -gA DB_RESOLVE_STATE=()
declare -ga DB_RESOLVE_ORDER=()
declare -ga DB_RESOLVE_STACK=()
declare -g DB_RESOLVE_LIMIT=0

dependency_items() {
  local value="${1//,/ }" item
  for item in $value; do printf '%s\n' "$item"; done
}

resolve_visit() {
  local requested="$1" id dependency canonical stack_text
  id="$(registry_resolve "$requested")" || die "Unknown module: $requested"
  case "${DB_RESOLVE_STATE[$id]:-}" in
    done) return 0 ;;
    visiting)
      stack_text="$(
        IFS=' -> '
        printf '%s' "${DB_RESOLVE_STACK[*]}"
      )"
      die "Dependency cycle detected: $stack_text -> $id"
      ;;
  esac
  ((${#DB_RESOLVE_STACK[@]} < DB_RESOLVE_LIMIT)) || die "Dependency graph exceeds safe depth"
  DB_RESOLVE_STATE["$id"]=visiting
  DB_RESOLVE_STACK+=("$id")
  while IFS= read -r dependency; do
    [[ -n "$dependency" ]] || continue
    canonical="$(registry_resolve "$dependency")" || die "Module $id has unresolved dependency: $dependency"
    resolve_visit "$canonical"
  done < <(dependency_items "$(metadata_value "$id" dependencies)")
  if [[ "${DB_INCLUDE_OPTIONAL:-0}" == 1 ]]; then
    while IFS= read -r dependency; do
      [[ -n "$dependency" ]] || continue
      canonical="$(registry_resolve "$dependency")" || die "Module $id has unresolved optional dependency: $dependency"
      resolve_visit "$canonical"
    done < <(dependency_items "$(metadata_value "$id" optional_dependencies)")
  fi
  unset "DB_RESOLVE_STACK[$((${#DB_RESOLVE_STACK[@]} - 1))]"
  DB_RESOLVE_STATE["$id"]="done"
  DB_RESOLVE_ORDER+=("$id")
}

resolve_modules() {
  local requested id conflict canonical application existing
  local -A selected=() applications=()
  DB_RESOLVE_STATE=()
  DB_RESOLVE_ORDER=()
  DB_RESOLVE_STACK=()
  DB_RESOLVE_LIMIT=$((${#DB_MODULE_IDS[@]} + 1))
  for requested in "$@"; do resolve_visit "$requested"; done
  for id in "${DB_RESOLVE_ORDER[@]}"; do selected["$id"]=1; done
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    while IFS= read -r conflict; do
      [[ -n "$conflict" ]] || continue
      canonical="$(registry_resolve "$conflict")" || die "Module $id has unresolved conflict: $conflict"
      [[ -z "${selected[$canonical]+x}" ]] || die "Module conflict: $id conflicts with $canonical"
    done < <(dependency_items "$(metadata_value "$id" conflicts)")
    application="$(metadata_value "$id" application)"
    if [[ -n "$application" ]]; then
      existing="${applications[$application]:-}"
      [[ -z "$existing" || "$existing" == "$id" ]] || die "Duplicate application source: $existing and $id both provide $application"
      applications["$application"]="$id"
    fi
  done
}

install_err_trap
