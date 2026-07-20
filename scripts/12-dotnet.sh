#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header dotnet "Installing the supported .NET 10 LTS SDK from Ubuntu feeds"
detect_os
[[ "$DB_OS_VERSION" == "24.04" || "$DB_OS_VERSION" == "26.04" ]] || die "No documented .NET package mapping for Ubuntu $DB_OS_VERSION"
apt_install dotnet-sdk-10.0
