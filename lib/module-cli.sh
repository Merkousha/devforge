#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/handlers.sh
source "$DB_ROOT/lib/handlers.sh"
# shellcheck source=lib/resolver.sh
source "$DB_ROOT/lib/resolver.sh"

module_cli_usage() {
  cat <<'EOF'
Usage: developer-bootstrap <command> [modules...] [options]

Module commands:
  install <module...>       Plan and install modules with dependencies
  remove <module...>        Remove tracked module-owned artifacts
  update <module...>        Update modules through their declared source
  verify <module...>        Run module-scoped verification
  info <module>             Show validated module metadata
  list [--category NAME]    List modules
  search <term>             Search IDs, names, categories, and descriptions
  dependencies <module>     Show deterministic dependency order
  status [module]           Show module state
  plan <module...>          Print a complete non-mutating operation plan
  sources [module...]       Show source, signing, update, and uninstall policy

Selection and safety options:
  --profile NAME            Expand a profile into module IDs
  --dry-run                 Print the same plan and perform no mutation
  --non-interactive         Never prompt for core operations
  --yes                     Confirm the displayed core-module plan
  --resume                  Skip successfully completed modules
  --with GROUPS             Optional comma-separated feature groups
  --include-optional        Include declared optional module dependencies
  --prefer apt|flatpak|snap Set package source preference
  --disable-snap            Reject Snap-backed modules
  --disable-flatpak         Reject Flatpak-backed modules
EOF
}

module_print_info() {
  local requested="$1" id field
  id="$(registry_resolve "$requested")" || die "Unknown module: $requested"
  for field in $DB_METADATA_FIELDS; do
    printf '%-24s %s\n' "$field:" "$(metadata_value "$id" "$field")"
  done
  printf '%-24s %s\n' 'origin:' "${DB_MODULE_ORIGIN[$id]}"
  printf '%-24s %s\n' 'path:' "${DB_MODULE_PATH[$id]}"
  [[ -z "${DB_PLUGIN_NAME[$id]}" ]] || printf '%-24s %s\n' 'plugin:' "${DB_PLUGIN_NAME[$id]} (enabled, trust required on first use)"
}

module_list() {
  local category="$1" id
  if [[ -z "$category" ]]; then
    printf 'Profiles:'
    while IFS= read -r profile_file; do printf ' %s' "$(basename "$profile_file" .conf)"; done < <(find "$DB_ROOT/profiles" -maxdepth 1 -type f -name '*.conf' | sort)
    printf '\n'
  fi
  printf '%-30s %-14s %s\n' MODULE CATEGORY DESCRIPTION
  while IFS= read -r id; do
    [[ -z "$category" || "$(metadata_value "$id" category)" == "$category" ]] || continue
    printf '%-30s %-14s %s\n' "$id" "$(metadata_value "$id" category)" "$(metadata_value "$id" description)"
  done < <(printf '%s\n' "${DB_MODULE_IDS[@]}" | sort)
}

module_search() {
  local term="${1,,}" id haystack found=1
  for id in "${DB_MODULE_IDS[@]}"; do
    haystack="${id} $(metadata_value "$id" name) $(metadata_value "$id" category) $(metadata_value "$id" description)"
    if [[ "${haystack,,}" == *"$term"* ]]; then
      printf '%-30s %s\n' "$id" "$(metadata_value "$id" description)"
      found=0
    fi
  done
  return "$found"
}

module_status_one() {
  local id="$1" status=not-installed
  if state_has failed "$id"; then
    status=failed
  elif state_has removed "$id"; then
    status=removed
  elif state_module_is_installed "$id"; then
    status=installed
  elif state_has skipped "$id"; then
    status=skipped
  elif module_is_detected "$id"; then
    status=available-unmanaged
  fi
  printf '%-30s %s\n' "$id" "$status"
}

module_is_detected() {
  local id="$1"
  [[ -n "$(metadata_value "$id" commands)" ]] || return 1
  module_commands_verify "$id" >/dev/null 2>&1
}

module_is_satisfied() {
  state_module_is_installed "$1" || module_is_detected "$1"
}

module_status() {
  local requested="${1:-}" id state_dir
  state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/developer-bootstrap"
  DB_STATE_DIR="$state_dir"
  export DB_STATE_DIR
  if [[ -n "$requested" ]]; then
    id="$(registry_resolve "$requested")" || die "Unknown module: $requested"
    module_status_one "$id"
  else
    while IFS= read -r id; do module_status_one "$id"; done < <(printf '%s\n' "${DB_MODULE_IDS[@]}" | sort)
  fi
}

validate_source_preferences() {
  local id source_type
  [[ "$DB_PREFER_SOURCE" =~ ^(apt|flatpak|snap)$ ]] || die "Invalid source preference: $DB_PREFER_SOURCE"
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    source_type="$(metadata_value "$id" source_type)"
    [[ "$DB_DISABLE_SNAP" != 1 || "$source_type" != snap ]] || die "$id requires Snap, but Snap is disabled"
    [[ "$DB_DISABLE_FLATPAK" != 1 || "$source_type" != flatpak ]] || die "$id requires Flatpak, but Flatpak is disabled"
  done
}

module_print_plan() {
  local operation="$1" requested_text="$2" id deps installed source files sudo_items session total=0 estimate
  printf 'Developer Bootstrap module plan\n'
  printf '  Operation:          %s\n' "$operation"
  printf '  Requested:          %s\n' "$requested_text"
  printf '  Source preference:  %s (Snap disabled: %s; Flatpak disabled: %s)\n' "$DB_PREFER_SOURCE" "$DB_DISABLE_SNAP" "$DB_DISABLE_FLATPAK"
  [[ -z "$DB_WITH" ]] || printf '  Optional features:   %s\n' "$DB_WITH"
  printf '  Resolved order:\n'
  for id in "${DB_RESOLVE_ORDER[@]}"; do printf '    - %s\n' "$id"; done
  printf '  Dependencies:\n'
  deps=0
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    [[ " $requested_text " == *" $id "* ]] && continue
    printf '    - %s\n' "$id"
    deps=1
  done
  ((deps)) || printf '    - none\n'
  printf '  Already installed:\n'
  installed=0
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    if module_is_satisfied "$id"; then
      if state_module_is_installed "$id"; then
        printf '    - %s (recorded)\n' "$id"
      else
        printf '    - %s (detected; preserved)\n' "$id"
      fi
      installed=1
    fi
  done
  ((installed)) || printf '    - none recorded\n'
  printf '  Package sources:\n'
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    source="$(metadata_value "$id" source)"
    printf '    - %s: %s (%s; %s)\n' "$id" "$source" "$(metadata_value "$id" source_type)" "$(metadata_value "$id" signing_method)"
  done
  printf '  Plugin trust:\n'
  local plugin_items=0 plugin trust_file="$DB_STATE_DIR/trusted-plugins"
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    plugin="${DB_PLUGIN_NAME[$id]}"
    [[ -n "$plugin" ]] || continue
    if [[ -f "$trust_file" ]] && grep -Fxq -- "$plugin" "$trust_file"; then
      printf '    - %s: trusted (%s)\n' "$id" "${DB_MODULE_PATH[$id]}"
    else
      printf '    - %s: UNTRUSTED; first use confirmation required (%s)\n' "$id" "${DB_MODULE_PATH[$id]}"
    fi
    plugin_items=1
  done
  ((plugin_items)) || printf '    - core modules only\n'
  printf '  Files modified:\n'
  files=0
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    [[ -n "$(metadata_value "$id" files_modified)" ]] || continue
    printf '    - %s: %s\n' "$id" "$(metadata_value "$id" files_modified)"
    files=1
  done
  ((files)) || printf '    - none declared\n'
  printf '  Sudo operations:\n'
  sudo_items=0
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    [[ "$(metadata_value "$id" requires_sudo)" == true ]] || continue
    printf '    - %s\n' "$id"
    sudo_items=1
  done
  ((sudo_items)) || printf '    - none\n'
  printf '  Session requirements:\n'
  session=0
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    if [[ "$(metadata_value "$id" requires_logout)" == true ]]; then
      printf '    - %s: logout/login may be required\n' "$id"
      session=1
    fi
    if [[ "$(metadata_value "$id" requires_reboot)" == true ]]; then
      printf '    - %s: reboot may be required\n' "$id"
      session=1
    fi
  done
  ((session)) || printf '    - none declared\n'
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    estimate="$(metadata_value "$id" estimated_download_mb)"
    [[ "$estimate" =~ ^[0-9]+$ ]] && ((total += estimate))
  done
  printf '  Estimated download: %s MiB (metadata estimate; repository dependencies may add more)\n' "$total"
}

module_dependency_failed() {
  local id="$1" dependency canonical
  while IFS= read -r dependency; do
    [[ -n "$dependency" ]] || continue
    canonical="$(registry_resolve "$dependency")" || return 0
    [[ "${DB_EXEC_RESULT[$canonical]:-ok}" != failed ]] || return 0
  done < <(dependency_items "$(metadata_value "$id" dependencies)")
  return 1
}

module_execute_order() {
  local operation="$1" id status=0 handler_operation
  handler_operation="$operation"
  declare -gA DB_EXEC_RESULT=()
  [[ "$operation" != remove ]] || handler_operation=uninstall
  for id in "${DB_RESOLVE_ORDER[@]}"; do
    if [[ "$operation" == install ]] && module_is_satisfied "$id"; then
      log_info "Already satisfied: $id"
      DB_EXEC_RESULT["$id"]=ok
      continue
    fi
    if [[ "$operation" != remove ]] && module_dependency_failed "$id"; then
      log_error "Skipping $id because a dependency failed"
      [[ "$operation" == verify ]] || state_mark skipped "$id"
      DB_EXEC_RESULT["$id"]=failed
      status=1
      continue
    fi
    DB_CURRENT_MODULE="$id"
    export DB_CURRENT_MODULE
    log_info "Starting $operation: $id"
    if module_handler_execute "$id" "$handler_operation"; then
      if [[ "$operation" == install || "$operation" == update ]]; then state_mark completed "$id"; fi
      DB_EXEC_RESULT["$id"]=ok
      log_info "Completed $operation: $id"
    else
      [[ "$operation" == verify ]] || state_mark failed "$id"
      DB_EXEC_RESULT["$id"]=failed
      status=1
      log_error "Failed $operation: $id"
    fi
  done
  return "$status"
}

module_sources() {
  local id requested
  printf '%-28s %-12s %-18s %-18s %s\n' MODULE TYPE SIGNING UPDATE UNINSTALL
  if (($#)); then
    for requested in "$@"; do
      id="$(registry_resolve "$requested")" || die "Unknown module: $requested"
      printf '%-28s %-12s %-18s %-18s %s\n' "$id" "$(metadata_value "$id" source_type)" "$(metadata_value "$id" signing_method)" "$(metadata_value "$id" update_mechanism)" "$(metadata_value "$id" uninstall_method)"
      printf '  source: %s\n  checksum: %s\n  support: %s\n' "$(metadata_value "$id" source)" "$(metadata_value "$id" checksum_policy)" "$(metadata_value "$id" support_status)"
    done
  else
    while IFS= read -r id; do
      printf '%-28s %-12s %-18s %-18s %s\n' "$id" "$(metadata_value "$id" source_type)" "$(metadata_value "$id" signing_method)" "$(metadata_value "$id" update_mechanism)" "$(metadata_value "$id" uninstall_method)"
    done < <(printf '%s\n' "${DB_MODULE_IDS[@]}" | sort)
  fi
}

validate_removal_dependents() {
  local id dependency canonical
  local -A selected=()
  for id in "${DB_RESOLVE_ORDER[@]}"; do selected["$id"]=1; done
  for id in "${DB_MODULE_IDS[@]}"; do
    [[ -z "${selected[$id]+x}" ]] || continue
    state_module_is_installed "$id" || continue
    while IFS= read -r dependency; do
      [[ -n "$dependency" ]] || continue
      canonical="$(registry_resolve "$dependency")" || continue
      [[ -z "${selected[$canonical]+x}" ]] || die "Cannot remove $canonical while installed module $id depends on it"
    done < <(dependency_items "$(metadata_value "$id" dependencies)")
  done
}

module_cli_main() {
  local command_name="$1"
  shift
  local profile="" category="" requested id requested_text operation index
  local -a modules=() profile_modules_array=() canonical_requested=() remove_order=()
  local -A remove_selected=()
  DB_DRY_RUN=0
  DB_NON_INTERACTIVE=0
  DB_ASSUME_YES=0
  DB_RESUME=0
  DB_WITH=""
  DB_INCLUDE_OPTIONAL=0
  DB_PREFER_SOURCE=apt
  DB_DISABLE_SNAP=0
  DB_DISABLE_FLATPAK=0
  while (($#)); do
    case "$1" in
      --profile)
        (($# >= 2)) || die "--profile requires a value"
        profile="$2"
        shift 2
        ;;
      --category)
        (($# >= 2)) || die "--category requires a value"
        category="$2"
        shift 2
        ;;
      --dry-run)
        DB_DRY_RUN=1
        shift
        ;;
      --non-interactive)
        DB_NON_INTERACTIVE=1
        shift
        ;;
      --yes)
        DB_ASSUME_YES=1
        DB_NON_INTERACTIVE=1
        shift
        ;;
      --resume)
        DB_RESUME=1
        shift
        ;;
      --with)
        (($# >= 2)) || die "--with requires a value"
        DB_WITH="$2"
        shift 2
        ;;
      --include-optional)
        DB_INCLUDE_OPTIONAL=1
        shift
        ;;
      --prefer)
        (($# >= 2)) || die "--prefer requires apt, flatpak, or snap"
        DB_PREFER_SOURCE="$2"
        shift 2
        ;;
      --disable-snap)
        DB_DISABLE_SNAP=1
        shift
        ;;
      --disable-flatpak)
        DB_DISABLE_FLATPAK=1
        shift
        ;;
      --help | -h)
        module_cli_usage
        return 0
        ;;
      --)
        shift
        while (($#)); do
          modules+=("$1")
          shift
        done
        ;;
      -*) die "Unknown option: $1" ;;
      *)
        modules+=("$1")
        shift
        ;;
    esac
  done
  export DB_DRY_RUN DB_NON_INTERACTIVE DB_ASSUME_YES DB_RESUME DB_WITH DB_INCLUDE_OPTIONAL DB_PREFER_SOURCE DB_DISABLE_SNAP DB_DISABLE_FLATPAK
  registry_load
  case "$command_name" in
    list)
      ((${#modules[@]} == 0)) || die "list accepts only --category"
      module_list "$category"
      return
      ;;
    search)
      ((${#modules[@]} == 1)) || die "search requires one term"
      module_search "${modules[0]}"
      return
      ;;
    info)
      ((${#modules[@]} == 1)) || die "info requires one module"
      module_print_info "${modules[0]}"
      return
      ;;
    sources)
      module_sources "${modules[@]}"
      return
      ;;
    status)
      ((${#modules[@]} <= 1)) || die "status accepts at most one module"
      module_status "${modules[0]:-}"
      return
      ;;
    dependencies)
      ((${#modules[@]} == 1)) || die "dependencies requires one module"
      resolve_modules "${modules[0]}"
      for id in "${DB_RESOLVE_ORDER[@]}"; do [[ "$id" == "$(registry_resolve "${modules[0]}")" ]] || printf '%s\n' "$id"; done
      return
      ;;
    install | update | remove | verify | plan) ;;
    *) die "Unknown module command: $command_name" ;;
  esac
  if [[ -n "$profile" ]]; then
    read -r -a profile_modules_array <<<"$(profile_module_ids "$profile")"
    modules+=("${profile_modules_array[@]}")
  fi
  if ((${#modules[@]} == 0)) && [[ -z "$profile" && ("$command_name" == install || "$command_name" == update) ]]; then
    read -r -a profile_modules_array <<<"$(profile_module_ids developer)"
    modules+=("${profile_modules_array[@]}")
    profile=developer
  fi
  ((${#modules[@]})) || die "$command_name requires modules or --profile"
  for requested in "${modules[@]}"; do
    canonical_requested+=("$(registry_resolve "$requested")") || die "Unknown module: $requested"
  done
  if [[ "$command_name" == remove ]]; then
    resolve_modules "${canonical_requested[@]}"
    for id in "${canonical_requested[@]}"; do remove_selected["$id"]=1; done
    for ((index = ${#DB_RESOLVE_ORDER[@]} - 1; index >= 0; index--)); do
      id="${DB_RESOLVE_ORDER[$index]}"
      [[ -z "${remove_selected[$id]+x}" ]] || remove_order+=("$id")
    done
    DB_RESOLVE_ORDER=("${remove_order[@]}")
    validate_removal_dependents
  else
    resolve_modules "${canonical_requested[@]}"
  fi
  validate_source_preferences
  requested_text="${canonical_requested[*]}"
  operation="$command_name"
  [[ "$operation" != plan ]] || operation=install
  module_print_plan "$operation" "$requested_text"
  [[ "$command_name" != plan && "$DB_DRY_RUN" != 1 ]] || return 0
  require_non_root
  if [[ "$DB_ASSUME_YES" != 1 && "$DB_NON_INTERACTIVE" != 1 ]]; then
    confirm "Proceed with this module plan?" no || {
      log_info "Operation cancelled"
      return 0
    }
  fi
  [[ "$operation" == verify ]] || state_init
  module_execute_order "$operation"
}

install_err_trap
