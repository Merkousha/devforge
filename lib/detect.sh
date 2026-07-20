#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/utils.sh
source "$DB_ROOT/lib/utils.sh"

detect_os() {
  local os_release_file="${DB_OS_RELEASE_FILE:-/etc/os-release}"
  [[ -r "$os_release_file" ]] || die "$os_release_file is unavailable"
  # shellcheck disable=SC1090
  source "$os_release_file"
  DB_OS_ID="${ID:-unknown}"
  DB_OS_VERSION="${VERSION_ID:-unknown}"
  DB_OS_CODENAME="${VERSION_CODENAME:-${UBUNTU_CODENAME:-unknown}}"
  DB_ARCH="$(dpkg --print-architecture 2>/dev/null || uname -m)"
  export DB_OS_ID DB_OS_VERSION DB_OS_CODENAME DB_ARCH
}

is_supported_os() {
  detect_os
  [[ "$DB_OS_ID" == "ubuntu" && "$DB_ARCH" == "amd64" && ("$DB_OS_VERSION" == "24.04" || "$DB_OS_VERSION" == "26.04") ]]
}

has_graphical_session() {
  [[ -n "${DISPLAY:-${WAYLAND_DISPLAY:-}}" ]] && [[ "${XDG_CURRENT_DESKTOP:-}" == *GNOME* ]]
}

has_internet() {
  [[ "${DB_TEST_NO_INTERNET:-0}" != "1" ]] || return 1
  if command_exists timeout; then
    timeout 8 getent ahosts archive.ubuntu.com >/dev/null 2>&1
  else
    getent ahosts archive.ubuntu.com >/dev/null 2>&1
  fi
}

detect_gpu_summary() {
  if command_exists lspci; then
    lspci -nnk 2>/dev/null | awk '
      BEGIN { IGNORECASE=1 }
      /^[0-9a-f].*(VGA|3D controller|Display controller)/ { show=1; print; next }
      show && /^[[:space:]]+Kernel/ { print; next }
      show && /^[^[:space:]]/ { show=0 }
    ' | sed -E 's/[[:space:]]+/ /g'
  else
    printf 'lspci unavailable\n'
  fi
}

detect_secure_boot() {
  if command_exists mokutil; then
    mokutil --sb-state 2>/dev/null || printf 'unknown\n'
  else
    printf 'mokutil unavailable\n'
  fi
}

install_err_trap
