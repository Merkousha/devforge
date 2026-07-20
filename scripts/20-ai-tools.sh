#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header ai-tools "Installing official AI development CLIs without collecting credentials"
if ! is_skipped codex && ! command_exists codex; then
  installer_url="https://chatgpt.com/codex/install.sh"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    download_file "$installer_url" "<temporary-file>/codex-install.sh"
    printf '[dry-run] review and execute the official Codex standalone installer\n'
  else
    temp_dir="$(mktemp -d)"
    trap 'rm -rf -- "$temp_dir"' EXIT
    download_file "$installer_url" "$temp_dir/codex-install.sh"
    log_info "Downloaded official Codex installer from $installer_url"
    [[ "$DB_NON_INTERACTIVE" == "1" ]] || sed -n '1,160p' "$temp_dir/codex-install.sh"
    run sh "$temp_dir/codex-install.sh"
  fi
fi
mise_bin="$(command -v mise 2>/dev/null || printf '%s' "$HOME/.local/bin/mise")"
if ! is_skipped claude && ! command_exists claude; then run "$mise_bin" exec node@lts -- npm install --global @anthropic-ai/claude-code; fi
if ! is_skipped gemini && ! command_exists gemini; then
  run "$mise_bin" exec node@lts -- npm install --global @google/gemini-cli
fi
state_manual_action "Authenticate Codex, Claude Code, and Gemini manually; this project never requests or records API keys"
