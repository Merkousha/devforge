#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
(($# == 0)) || die "report does not accept arguments"
module_header report "Generating a redacted Markdown report"
report_file="${DEVELOPER_BOOTSTRAP_REPORT_PATH:-$DB_ROOT/bootstrap-report.md}"
if [[ "$DB_DRY_RUN" == "1" ]]; then
  printf '[dry-run] generate redacted report at %s\n' "$report_file"
  exit 0
fi
detect_os
state_dir="${DB_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/developer-bootstrap}"
profile="$(state_get selected-profile 2>/dev/null || printf unknown)"
list_state() {
  local file="$1"
  if [[ -s "$file" ]]; then sed 's/^/- /' "$file"; else printf '%s\n' '- None recorded'; fi
}
versions=""
verification_results=""
for command_name in git ssh zsh tmux mise python3 uv pipx node npm pnpm dotnet go rustc cargo code docker nmap ffuf httpx subfinder katana nuclei amass gobuster feroxbuster sqlmap wireshark; do
  versions+="- ${command_name}: $(command_version "$command_name")"$'\n'
  if command_exists "$command_name"; then
    verification_results+="- PASS: ${command_name}"$'\n'
  else
    verification_results+="- MISSING: ${command_name}"$'\n'
  fi
done
{
  printf '# Developer Bootstrap Report\n\n'
  printf -- '- Timestamp: %s\n' "$(date -u +'%Y-%m-%dT%H:%M:%SZ')"
  printf -- '- OS: Ubuntu %s (%s)\n' "$DB_OS_VERSION" "$DB_OS_CODENAME"
  printf -- '- Kernel: %s\n' "$(uname -r)"
  printf -- '- Architecture: %s\n' "$DB_ARCH"
  printf -- '- CPU: %s\n' "$(lscpu 2>/dev/null | awk -F: '/Model name/{gsub(/^[ \t]+/,"",$2); print $2; exit}' || printf unknown)"
  printf -- '- RAM: %s\n' "$(awk '/MemTotal/{printf "%.1f GiB", $2/1048576}' /proc/meminfo)"
  printf -- '- Selected profile: %s\n\n' "$profile"
  # Literal backticks are Markdown fences, not shell substitutions.
  # shellcheck disable=SC2016
  printf '## GPU summary\n\n```text\n%s\n```\n\n' "$(detect_gpu_summary)"
  printf '## Successful modules\n\n'
  list_state "$state_dir/completed"
  printf '\n'
  printf '## Skipped modules\n\n'
  list_state "$state_dir/skipped"
  printf '\n'
  printf '## Failed modules\n\n'
  list_state "$state_dir/failed"
  printf '\n'
  printf '## Installed software and versions\n\n%s\n' "$versions"
  printf '### Versions recorded during installation\n\n'
  list_state "$state_dir/versions.tsv"
  printf '\n'
  printf '## Added repositories\n\n'
  list_state "$state_dir/repositories.tsv"
  printf '\n'
  printf '## Modified configuration files\n\n'
  list_state "$state_dir/configs.tsv"
  printf '\n'
  printf '## Backup locations\n\n'
  list_state "$state_dir/backups.tsv"
  printf '\n'
  # shellcheck disable=SC2016
  printf '## Verification results\n\n%s\nRun `bin/developer-bootstrap doctor` for expanded diagnostics.\n\n' "$verification_results"
  printf '## Manual actions required\n\n'
  list_state "$state_dir/manual-actions"
  printf '\n'
  printf '## Session requirements\n\n- Reboot required: %s\n- Logout/login required: %s\n\n' "$([[ -e /var/run/reboot-required ]] && printf yes || printf no)" "$(state_get logout-required 2>/dev/null || printf no)"
  printf '## Suggested next steps\n\n- Review manual actions.\n- Authenticate developer tools directly with their vendors.\n- Run the doctor command after logging in again.\n'
} | redact >"$report_file"
chmod 600 "$report_file"
log_info "Report written to $report_file"
