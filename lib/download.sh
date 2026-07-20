#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/utils.sh
source "$DB_ROOT/lib/utils.sh"

download_file() {
  local url="$1" destination="$2" expected_sha256="${3:-}"
  [[ "$url" == https://* ]] || die "Refusing non-HTTPS download: $url"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    printf '[dry-run] download %s -> %s\n' "$url" "$destination"
    return 0
  fi
  mkdir -p "$(dirname "$destination")"
  if command_exists curl; then
    curl --fail --location --proto '=https' --tlsv1.2 --retry 3 --output "$destination" "$url"
  elif command_exists wget; then
    wget --https-only --tries=3 --output-document="$destination" "$url"
  else
    die "curl or wget is required"
  fi
  if [[ -n "$expected_sha256" ]]; then
    printf '%s  %s\n' "$expected_sha256" "$destination" | sha256sum --check --status - || die "Checksum mismatch for $url"
  fi
}

install_err_trap
