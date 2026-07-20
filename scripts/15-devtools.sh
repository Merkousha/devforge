#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header devtools "Installing development utilities from Ubuntu repositories"
apt_install gh direnv clang gdb valgrind strace ltrace
if ! command_exists lazygit; then
  log_warn "lazygit was not installed automatically; select a verified upstream release if Ubuntu does not provide it"
  state_manual_action "Install lazygit from a verified jesseduffield/lazygit release if desired"
fi
if ! is_skipped lazydocker; then state_manual_action "Install lazydocker from a verified jesseduffield/lazydocker release if desired"; fi
