#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header rust "Installing Rust stable with rustup in user space"
if ! command_exists rustup && [[ ! -x "$HOME/.cargo/bin/rustup" ]]; then
  installer_url="https://sh.rustup.rs"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    download_file "$installer_url" "<temporary-file>/rustup-init.sh"
    printf '[dry-run] review and execute rustup-init.sh -y --no-modify-path\n'
  else
    temp_dir="$(mktemp -d)"
    trap 'rm -rf -- "$temp_dir"' EXIT
    download_file "$installer_url" "$temp_dir/rustup-init.sh"
    log_info "Downloaded official rustup installer from $installer_url"
    if [[ "$DB_NON_INTERACTIVE" != "1" ]]; then
      sed -n '1,160p' "$temp_dir/rustup-init.sh"
      confirm "Execute the displayed rustup installer as $USER?" no || exit 0
    fi
    run sh "$temp_dir/rustup-init.sh" -y --no-modify-path
  fi
fi
rustup_bin="$(command -v rustup 2>/dev/null || printf '%s' "$HOME/.cargo/bin/rustup")"
run "$rustup_bin" toolchain install stable --profile default
run "$rustup_bin" component add rustfmt clippy --toolchain stable
if [[ "$DB_DRY_RUN" != "1" ]]; then
  state_record_version rustc "$("$HOME/.cargo/bin/rustc" --version)"
  state_record_version cargo "$("$HOME/.cargo/bin/cargo" --version)"
fi
