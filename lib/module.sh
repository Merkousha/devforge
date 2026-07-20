#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/apt.sh
source "$DB_ROOT/lib/apt.sh"
# shellcheck source=lib/config.sh
source "$DB_ROOT/lib/config.sh"
# shellcheck source=lib/detect.sh
source "$DB_ROOT/lib/detect.sh"
# shellcheck source=lib/verify.sh
source "$DB_ROOT/lib/verify.sh"

: "${DB_PROFILE:=developer}"
: "${DB_SKIP:=}"
: "${DB_DRY_RUN:=0}"
: "${DB_NON_INTERACTIVE:=0}"

manifest_lines() { sed -E '/^[[:space:]]*(#|$)/d' "$1"; }
is_skipped() { csv_contains "$DB_SKIP" "$1"; }

module_header() { log_info "[$1] $2"; }

install_err_trap
