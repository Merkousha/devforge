#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DB_ROOT
# shellcheck source=lib/state.sh
source "$DB_ROOT/lib/state.sh"
install_err_trap

usage() {
  cat <<'EOF'
Usage: ./uninstall.sh [--dry-run] (--module NAME | --all)

Restore recorded configuration and remove only changes tracked by this project.

Options:
  --dry-run       Show actions without changing the system
  --module NAME   Remove tracked changes for one module
  --all           Remove all safely identifiable tracked changes
  --help          Show this help
EOF
}

target_module=""
all=0
DB_DRY_RUN=0
DB_NON_INTERACTIVE=0
while (($#)); do
  case "$1" in
    --dry-run)
      DB_DRY_RUN=1
      shift
      ;;
    --module)
      (($# >= 2)) || die "--module requires a value"
      target_module="$2"
      shift 2
      ;;
    --all)
      all=1
      shift
      ;;
    --help | -h)
      usage
      exit 0
      ;;
    *) die "Unknown uninstall option: $1" ;;
  esac
done
[[ "$all" == "1" || -n "$target_module" ]] || die "Choose --module NAME or --all"
[[ "$all" != "1" || -z "$target_module" ]] || die "--all and --module are mutually exclusive"
readonly allowed_modules="preflight system-update core git-ssh shell fonts docker editors browsers language-manager python node dotnet go rust devtools databases api-tools security-tools productivity ai-tools gnome cleanup healthcheck report"
[[ -z "$target_module" || " $allowed_modules " == *" $target_module "* ]] || die "Unknown module: $target_module"
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/developer-bootstrap"
[[ -d "$state_dir" ]] || {
  log_info "No developer-bootstrap state exists; nothing to uninstall"
  exit 0
}
DB_STATE_DIR="$state_dir"
export DB_STATE_DIR DB_DRY_RUN DB_NON_INTERACTIVE

if [[ "$DB_DRY_RUN" != "1" ]]; then
  confirm "Remove recorded ${target_module:-all} developer-bootstrap changes?" no || {
    log_info "Uninstall cancelled"
    exit 0
  }
fi

matches_module() { [[ "$all" == "1" || "$1" == "$target_module" ]]; }
is_safe_package_name() { [[ "$1" =~ ^[a-z0-9][a-z0-9+.-]*$ ]]; }
is_safe_source_path() { [[ "$1" =~ ^/etc/apt/sources\.list\.d/[A-Za-z0-9][A-Za-z0-9._-]*\.sources$ ]]; }
is_safe_keyring_path() { [[ "$1" =~ ^/etc/apt/keyrings/[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; }
is_safe_home_path() {
  local normalized
  normalized="$(realpath -m -s -- "$1")"
  [[ "$normalized" == "$1" && "$normalized" == "$HOME/"* ]]
}
is_safe_backup_path() {
  local normalized
  normalized="$(realpath -m -s -- "$1")"
  [[ "$normalized" == "$1" && "$normalized" == "$state_dir/backups/"* && -e "$normalized" ]]
}

if [[ -s "$state_dir/installed.tsv" ]]; then
  while IFS=$'\t' read -r kind module item; do
    [[ -n "$kind" && -n "$item" ]] || continue
    matches_module "$module" || continue
    case "$kind" in
      apt) is_safe_package_name "$item" && run_as_root env DEBIAN_FRONTEND=noninteractive apt-get remove -y -- "$item" ;;
      snap) is_safe_package_name "$item" && run_as_root snap remove "$item" ;;
      symlink)
        [[ "$item" == "$HOME/.local/bin/"* && -L "$item" ]] && run rm -- "$item" || true
        ;;
      directory)
        [[ "$item" == "$HOME/.local/share/fonts/JetBrainsMonoNerdFont" ]] && run rm -rf -- "$item" || true
        ;;
      *) log_warn "Unknown tracked install type: $kind" ;;
    esac
  done <"$state_dir/installed.tsv"
fi

if [[ -s "$state_dir/repositories.tsv" ]]; then
  while IFS=$'\t' read -r module name source_file keyring source_status key_status; do
    matches_module "$module" || continue
    [[ "$source_status" == "created" ]] && is_safe_source_path "$source_file" && run_as_root rm -f -- "$source_file"
    [[ "$key_status" == "created" ]] && is_safe_keyring_path "$keyring" && run_as_root rm -f -- "$keyring"
    log_info "Removed tracked repository: $name"
  done <"$state_dir/repositories.tsv"
fi

if [[ -s "$state_dir/configs.tsv" ]]; then
  while IFS=$'\t' read -r module target disposition expected_checksum; do
    matches_module "$module" || continue
    is_safe_home_path "$target" && [[ -f "$target" ]] || continue
    current_checksum="$(sha256sum "$target" | awk '{print $1}')"
    if [[ "$disposition" == "replaced" ]]; then continue; fi
    if [[ "$current_checksum" != "$expected_checksum" ]]; then
      log_warn "Preserving user-modified generated configuration: $target"
      continue
    fi
    if [[ "$DB_DRY_RUN" == "1" ]] || confirm "Remove unchanged generated configuration $target?" no; then run rm -- "$target"; fi
  done < <(tac "$state_dir/configs.tsv")
fi

if [[ -s "$state_dir/backups.tsv" ]]; then
  while IFS=$'\t' read -r module target backup; do
    matches_module "$module" || continue
    is_safe_backup_path "$backup" || continue
    if is_safe_home_path "$target"; then
      if [[ "$DB_DRY_RUN" == "1" ]] || confirm "Restore $target from $backup?" no; then run cp -aT -- "$backup" "$target"; fi
    elif is_safe_source_path "$target" || is_safe_keyring_path "$target"; then
      if [[ "$DB_DRY_RUN" == "1" ]] || confirm "Restore system file $target from $backup?" no; then run_as_root cp --preserve=mode,timestamps -- "$backup" "$target"; fi
    fi
  done < <(tac "$state_dir/backups.tsv")
fi

if [[ ("$all" == "1" || "$target_module" == "gnome") && -s "$state_dir/gnome/settings.tsv" ]] && command_exists gsettings; then
  while IFS=$'\t' read -r schema key value; do run gsettings set "$schema" "$key" "$value"; done <"$state_dir/gnome/settings.tsv"
fi
log_info "Uninstall pass complete. User projects, untracked tools, and backups were preserved."
