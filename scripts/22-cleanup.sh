#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header cleanup "Performing conservative package cache cleanup"
if [[ "$DB_DRY_RUN" == "1" ]]; then
  run_as_root apt-get -s autoremove
  run_as_root apt-get autoclean
  exit 0
fi
proposal="$(apt-get -s autoremove 2>/dev/null || true)"
printf '%s\n' "$proposal"
if grep -q '^Remv ' <<<"$proposal" && confirm "Run apt autoremove for exactly the proposed packages?" no; then run_as_root env DEBIAN_FRONTEND=noninteractive apt-get autoremove -y; fi
run_as_root apt-get autoclean
