#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header core "Installing Ubuntu-supported command-line tools"
mapfile -t packages < <(manifest_lines "$DB_ROOT/manifests/apt.txt")
apt_install "${packages[@]}"
ensure_local_symlink batcat bat
ensure_local_symlink fdfind fd
