#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header system-update "Refreshing Ubuntu package metadata and applying safe upgrades"
apt_update
run_as_root env DEBIAN_FRONTEND=noninteractive apt-get upgrade -y
