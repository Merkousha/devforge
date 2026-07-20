#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header browsers "Installing optional browsers from official sources"
if ! is_skipped chrome; then
  source_definition="Types: deb
URIs: https://dl.google.com/linux/chrome/deb
Suites: stable
Components: main
Architectures: amd64
Signed-By: __KEYRING__"
  apt_add_deb822_repository google-chrome https://dl.google.com/linux/linux_signing_key.pub /etc/apt/keyrings/google-chrome.gpg "$source_definition"
  apt_update
  apt_install google-chrome-stable
fi
if ! is_skipped firefox; then
  state_manual_action "Firefox Developer Edition is not installed automatically because Mozilla does not provide a versioned Ubuntu APT package; download it from https://www.mozilla.org/firefox/developer/"
fi
