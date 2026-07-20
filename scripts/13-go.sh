#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header go "Installing stable Go through mise"
mise_bin="$(command -v mise 2>/dev/null || printf '%s' "$HOME/.local/bin/mise")"
existing_go="$(command -v go 2>/dev/null || true)"
if [[ -n "$existing_go" && "$existing_go" != "$HOME/.local/share/mise/"* && "$existing_go" != "$HOME/.mise/"* ]]; then
  log_warn "Healthy existing Go preserved at $existing_go; mise will not install a duplicate runtime"
  state_manual_action "Migrate the existing Go installation to mise manually if desired; nothing was removed"
  exit 0
elif [[ "$DB_DRY_RUN" == "1" || -x "$mise_bin" ]]; then
  run "$mise_bin" install go@latest
else
  die "mise is required for managed Go"
fi
run mkdir -p "$HOME/.local/bin"
if [[ "$DB_DRY_RUN" != "1" ]]; then state_record_version go "$("$mise_bin" exec go@latest -- go version)"; fi
