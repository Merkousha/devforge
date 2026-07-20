#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header databases "Installing database clients only"
apt_install postgresql-client redis-tools sqlite3
state_manual_action "DBeaver is optional; install the current official package from https://dbeaver.io/download/ after reviewing its signature"
