#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
export DB_ROOT
# shellcheck source=lib/state.sh
source "$DB_ROOT/lib/state.sh"
# shellcheck source=lib/detect.sh
source "$DB_ROOT/lib/detect.sh"

readonly DB_ONLY_MODULES="preflight system-update core git-ssh shell fonts docker editors browsers language-manager python node dotnet go rust devtools databases api-tools security-tools productivity ai-tools gnome cleanup healthcheck report"
readonly DB_SKIP_ITEMS="$DB_ONLY_MODULES chrome firefox postman bruno oh-my-zsh lazydocker ssh-key docker-group docker-hello-world wireshark-capture nuclei-templates hiddify obsidian bitwarden flameshot extension-manager gnome-tweaks codex claude gemini vscode-extensions masscan testssl dalfox gau waybackurls"

bootstrap_usage() {
  cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Bootstrap an Ubuntu development workstation safely.

Options:
  --profile NAME          minimal, developer, security, or full (default: developer)
  --only LIST             Run only comma-separated modules plus mandatory preflight
  --skip LIST             Skip comma-separated modules or optional components
  --dry-run               Print planned commands without mutating the system
  --non-interactive       Never prompt; preserve conflicting configuration files
  --resume                Skip modules recorded as completed
  --verbose               Enable debug logging
  --help                  Show this help

Examples:
  ./install.sh --profile minimal
  ./install.sh --only docker,node,python
  ./install.sh --profile full --skip chrome,postman
  ./install.sh --dry-run --non-interactive --profile full
EOF
}

validate_csv() {
  local option="$1" csv="$2" allowed="$3" item
  [[ -n "$csv" ]] || die "$option requires a non-empty comma-separated value"
  IFS=',' read -r -a items <<<"$csv"
  for item in "${items[@]}"; do
    [[ "$item" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "Invalid value for $option: $item"
    [[ " $allowed " == *" $item "* ]] || die "Unknown value for $option: $item"
  done
}

profile_modules() {
  local profile_file="$DB_ROOT/profiles/$1.conf"
  [[ -r "$profile_file" ]] || die "Profile not found: $1"
  local MODULES="" module legacy_modules=""
  # shellcheck disable=SC1090
  source "$profile_file"
  for module in $MODULES; do
    case "$module" in
      system/preflight) module=preflight ;;
      system/update) module=system-update ;;
      core/base) module=core ;;
      vcs/git-ssh) module=git-ssh ;;
      shell/workstation) module=shell ;;
      desktop/fonts) module=fonts ;;
      containers/docker) module=docker ;;
      editors/vscode) module=editors ;;
      browsers/chrome) module=browsers ;;
      languages/mise) module=language-manager ;;
      languages/python) module=python ;;
      languages/node) module=node ;;
      languages/dotnet) module=dotnet ;;
      languages/go) module=go ;;
      languages/rust) module=rust ;;
      devtools/core) module=devtools ;;
      databases/clients) module=databases ;;
      api/bruno) module=api-tools ;;
      security/toolkit) module=security-tools ;;
      desktop/productivity) module=productivity ;;
      ai/toolkit) module=ai-tools ;;
      desktop/gnome) module=gnome ;;
      system/cleanup) module=cleanup ;;
      diagnostics/healthcheck) module=healthcheck ;;
      diagnostics/report) module=report ;;
      *) die "Profile $1 contains no legacy mapping for module: $module" ;;
    esac
    legacy_modules+="${legacy_modules:+ }$module"
  done
  printf '%s' "$legacy_modules"
}

module_script() {
  local module="$1" file
  file="$(find "$DB_ROOT/scripts" -maxdepth 1 -type f -name "[0-9][0-9]-${module}.sh" -print -quit)"
  [[ -n "$file" ]] || die "No script implements module: $module"
  printf '%s' "$file"
}

run_module() {
  local module="$1" script status=0
  if csv_contains "$DB_SKIP" "$module"; then
    log_info "Skipping module by request: $module"
    state_mark skipped "$module"
    DB_RUN_SKIPPED+="${DB_RUN_SKIPPED:+,}$module"
    return 0
  fi
  if [[ "$module" != "preflight" && "$module" != "healthcheck" && "$module" != "report" && "$DB_RESUME" == "1" ]] && state_has completed "$module"; then
    log_info "Resume: already completed: $module"
    DB_RUN_SKIPPED+="${DB_RUN_SKIPPED:+,}$module(resumed)"
    return 0
  fi
  script="$(module_script "$module")"
  DB_CURRENT_MODULE="$module"
  export DB_CURRENT_MODULE
  log_info "Starting module: $module"
  if bash "$script"; then
    state_mark completed "$module"
    DB_RUN_SUCCESSFUL+="${DB_RUN_SUCCESSFUL:+,}$module"
    log_info "Completed module: $module"
  else
    status=$?
    state_mark failed "$module"
    log_error "Module failed: $module (exit $status); continuing with independent modules"
    DB_FAILED_MODULES+="${DB_FAILED_MODULES:+,}$module"
    DB_RUN_FAILED+="${DB_RUN_FAILED:+,}$module"
  fi
  export DB_FAILED_MODULES
}

print_summary() {
  printf '\nDeveloper Bootstrap summary\n'
  printf '  Profile:          %s\n' "$DB_PROFILE"
  printf '  Dry run:          %s\n' "$DB_DRY_RUN"
  printf '  Successful steps: %s\n' "${DB_RUN_SUCCESSFUL:-none}"
  printf '  Skipped steps:    %s\n' "${DB_RUN_SKIPPED:-none}"
  printf '  Failed steps:     %s\n' "${DB_RUN_FAILED:-none}"
  printf '  Reboot required:  %s\n' "$([[ -e /var/run/reboot-required ]] && printf yes || printf no)"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    printf '  State:            no state changes made\n'
    printf '  Logout required:  not changed in dry-run\n'
    printf '  Manual actions:   not recorded in dry-run\n'
  else
    printf '  Logout required:  %s\n' "$(state_get logout-required 2>/dev/null || printf no)"
    printf '  Manual actions:   %s\n' "$DB_STATE_DIR/manual-actions"
  fi
}

bootstrap_main() {
  DB_PROFILE="developer"
  DB_ONLY=""
  DB_SKIP=""
  DB_DRY_RUN=0
  DB_NON_INTERACTIVE=0
  DB_RESUME=0
  DB_VERBOSE=0
  DB_FAILED_MODULES=""
  DB_RUN_SUCCESSFUL=""
  DB_RUN_SKIPPED=""
  DB_RUN_FAILED=""

  while (($#)); do
    case "$1" in
      --profile)
        (($# >= 2)) || die "--profile requires a value"
        DB_PROFILE="$2"
        shift 2
        ;;
      --only)
        (($# >= 2)) || die "--only requires a value"
        DB_ONLY="$2"
        shift 2
        ;;
      --skip)
        (($# >= 2)) || die "--skip requires a value"
        DB_SKIP="$2"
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
      --resume)
        DB_RESUME=1
        shift
        ;;
      --verbose)
        DB_VERBOSE=1
        shift
        ;;
      --help | -h)
        bootstrap_usage
        return 0
        ;;
      --)
        shift
        (($# == 0)) || die "Unexpected positional arguments: $*"
        ;;
      -*) die "Unknown option: $1" ;;
      *) die "Unexpected positional argument: $1" ;;
    esac
  done

  [[ "$DB_PROFILE" =~ ^(minimal|developer|security|full)$ ]] || die "Unknown profile: $DB_PROFILE"
  [[ -z "$DB_ONLY" ]] || validate_csv --only "$DB_ONLY" "$DB_ONLY_MODULES"
  [[ -z "$DB_SKIP" ]] || validate_csv --skip "$DB_SKIP" "$DB_SKIP_ITEMS"
  csv_contains "$DB_SKIP" preflight && die "The safety preflight cannot be skipped"
  export DB_PROFILE DB_ONLY DB_SKIP DB_DRY_RUN DB_NON_INTERACTIVE DB_RESUME DB_VERBOSE DB_FAILED_MODULES

  require_non_root
  state_init
  state_set selected-profile "$DB_PROFILE"
  local modules module
  modules="${DB_ONLY//,/ }"
  if [[ -n "$modules" ]]; then
    [[ " $modules " == *" preflight "* ]] || modules="preflight $modules"
  else
    modules="$(profile_modules "$DB_PROFILE")"
  fi
  for module in $modules; do
    run_module "$module"
    if [[ "$module" == "preflight" && -n "$DB_FAILED_MODULES" ]]; then
      log_error "Safety preflight failed; no installation modules will run"
      break
    fi
  done
  print_summary
  [[ -z "$DB_FAILED_MODULES" ]] || return 1
}

install_err_trap
