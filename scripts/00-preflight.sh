#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header preflight "Validating host and safety prerequisites"
require_non_root
if ! is_supported_os; then
  die "Supported hosts are Ubuntu 24.04/26.04 amd64; found ${DB_OS_ID} ${DB_OS_VERSION} ${DB_ARCH}"
fi
log_info "Detected Ubuntu $DB_OS_VERSION ($DB_OS_CODENAME) on $DB_ARCH"
if [[ "$DB_DRY_RUN" != "1" ]]; then
  command_exists sudo || die "sudo is required"
  has_internet || die "DNS resolution for archive.ubuntu.com failed"
  available_kib="$(df -Pk "$HOME" | awk 'NR==2{print $4}')"
  ((available_kib >= 5242880)) || log_warn "Less than 5 GiB is available under HOME"
fi
gpu_summary="$(detect_gpu_summary || true)"
printf '%s\n' "$gpu_summary"
if grep -qi nvidia <<<"$gpu_summary"; then
  state_manual_action "Review NVIDIA options in Ubuntu Additional Drivers; this project does not install or switch graphics drivers"
fi
log_info "Secure Boot: $(detect_secure_boot | tr '\n' ' ')"
