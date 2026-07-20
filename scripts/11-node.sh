#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header node "Installing Node.js LTS through mise and enabling Corepack"
mise_bin="$(command -v mise 2>/dev/null || printf '%s' "$HOME/.local/bin/mise")"
existing_node="$(command -v node 2>/dev/null || true)"
if [[ -n "$existing_node" && "$existing_node" != "$HOME/.local/share/mise/"* && "$existing_node" != "$HOME/.mise/"* ]]; then
  log_warn "Healthy existing Node.js preserved at $existing_node; mise will not install a duplicate runtime"
  [[ -d "$HOME/.nvm" || -n "${NVM_DIR:-}" ]] && state_manual_action "Migrate nvm-managed Node.js to mise manually only after reviewing project version files"
  state_manual_action "Existing Node.js remains authoritative; no runtime was removed"
  exit 0
fi
if [[ "$DB_DRY_RUN" == "1" || -x "$mise_bin" ]]; then
  run "$mise_bin" install node@lts
  run "$mise_bin" exec node@lts -- corepack enable
  run "$mise_bin" exec node@lts -- corepack prepare pnpm@latest --activate
  if [[ "$DB_DRY_RUN" != "1" ]]; then
    state_record_version node "$("$mise_bin" exec node@lts -- node --version)"
    state_record_version npm "$("$mise_bin" exec node@lts -- npm --version)"
    state_record_version pnpm "$("$mise_bin" exec node@lts -- pnpm --version)"
  fi
else
  die "mise is required for managed Node.js"
fi
