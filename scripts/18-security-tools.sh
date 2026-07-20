#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header security-tools "Installing tools for explicitly authorized security testing"
log_warn "Use these tools only on systems you own or have explicit permission to test. No scans will be run."
apt_install nmap wireshark tshark sqlmap
mise_bin="$(command -v mise 2>/dev/null || printf '%s' "$HOME/.local/bin/mise")"
run mkdir -p "$HOME/.local/bin"
while IFS=$'\t' read -r command_name module; do
  [[ -n "$command_name" && -n "$module" ]] || continue
  is_skipped "$command_name" && continue
  if command_exists "$command_name"; then
    log_info "$command_name is already installed"
  elif [[ "$DB_DRY_RUN" == "1" || -x "$mise_bin" ]]; then
    run env GOBIN="$HOME/.local/bin" "$mise_bin" exec go@latest -- go install "$module"
    state_record_version "$command_name" "${module##*@}"
  else
    log_warn "Skipping $command_name because mise/Go is unavailable"
  fi
done < <(manifest_lines "$DB_ROOT/manifests/go-tools.txt")
cargo_bin="$(command -v cargo 2>/dev/null || printf '%s' "$HOME/.cargo/bin/cargo")"
if ! command_exists feroxbuster; then
  run "$cargo_bin" install --locked feroxbuster --version 2.11.0
  state_record_version feroxbuster 2.11.0
fi
if ! is_skipped wireshark-capture; then
  log_warn "Non-root packet capture exposes network traffic to members of the wireshark group."
  if confirm "Allow $USER to capture packets without root?" no; then
    run_as_root usermod -aG wireshark "$USER"
    [[ ! -x /usr/bin/dumpcap ]] || run_as_root setcap cap_net_raw,cap_net_admin+eip /usr/bin/dumpcap
    state_set logout-required yes
  fi
fi
if command_exists nuclei && ! is_skipped nuclei-templates && confirm "Update Nuclei templates without scanning any target?" no; then run nuclei -update-templates; fi
state_manual_action "Burp Suite Community: use PortSwigger's current official Linux installer; automatic installation is withheld because no stable signed APT repository or checksum feed is published"
if ! is_skipped masscan && [[ "${DEVELOPER_BOOTSTRAP_MASSCAN:-0}" == "1" ]]; then apt_install masscan; fi
if ! is_skipped testssl && [[ "${DEVELOPER_BOOTSTRAP_TESTSSL:-0}" == "1" ]]; then state_manual_action "Clone drwetter/testssl.sh at a reviewed release tag"; fi
