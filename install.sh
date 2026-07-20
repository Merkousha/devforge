#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DB_ROOT
# shellcheck source=lib/logger.sh
source "$DB_ROOT/lib/logger.sh"
install_err_trap
# shellcheck source=bootstrap.sh
source "$DB_ROOT/bootstrap.sh"

bootstrap_main "$@"
