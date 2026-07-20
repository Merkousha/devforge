#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
if (($#)); then
  [[ "$#" == "1" && "$1" == "--doctor" ]] || die "healthcheck accepts only the internal --doctor flag"
fi
module_header healthcheck "Running non-mutating workstation diagnostics"
if is_supported_os; then printf 'PASS  OS Ubuntu %s %s\n' "$DB_OS_VERSION" "$DB_ARCH"; else printf 'WARN  unsupported OS or architecture\n'; fi
if has_internet; then
  printf 'PASS  DNS resolution\n'
  if command_exists wget && wget --spider --quiet --timeout=8 --tries=1 https://archive.ubuntu.com/ubuntu/; then
    printf 'PASS  HTTPS internet access\n'
  else
    printf 'WARN  HTTPS internet check failed or wget is unavailable\n'
  fi
else
  printf 'WARN  DNS resolution failed; HTTPS check skipped\n'
fi
printf 'INFO  disk available: %s\n' "$(df -hP "$HOME" | awk 'NR==2{print $4}')"
printf 'INFO  RAM: %s\n' "$(awk '/MemTotal/{printf "%.1f GiB", $2/1048576}' /proc/meminfo)"
if command_exists sudo; then
  printf 'PASS  sudo command available\n'
  sudo -n -l >/dev/null 2>&1 && printf 'PASS  sudo policy permits non-interactive inspection\n' || printf 'INFO  sudo access requires interactive authentication\n'
else
  printf 'WARN  sudo unavailable\n'
fi
if command_exists apt-get; then apt-get check >/dev/null 2>&1 && printf 'PASS  APT dependency health\n' || printf 'WARN  APT dependency problems\n'; fi
if command_exists dpkg; then [[ -z "$(dpkg --audit 2>/dev/null)" ]] && printf 'PASS  no partially installed packages\n' || printf 'WARN  dpkg reports incomplete packages\n'; fi
for command_name in git ssh zsh tmux mise python3 uv pipx node npm pnpm dotnet go rustc cargo code docker nmap ffuf httpx subfinder katana nuclei amass gobuster feroxbuster sqlmap wireshark; do verify_command "$command_name" || true; done
if command_exists docker; then
  docker compose version >/dev/null 2>&1 && printf 'PASS  Docker Compose plugin\n' || printf 'WARN  Docker Compose plugin unavailable\n'
  docker buildx version >/dev/null 2>&1 && printf 'PASS  Docker Buildx plugin\n' || printf 'WARN  Docker Buildx plugin unavailable\n'
  systemctl is-active --quiet docker 2>/dev/null && printf 'PASS  Docker service active\n' || printf 'WARN  Docker service inactive or unavailable\n'
  docker system df 2>/dev/null | sed 's/^/INFO  Docker disk usage: /' || printf 'WARN  Docker disk usage unavailable\n'
  if [[ -S /var/run/docker.sock ]]; then
    socket_mode="$(stat -c '%A %U:%G' /var/run/docker.sock 2>/dev/null || printf unknown)"
    printf 'INFO  Docker socket permissions: %s\n' "$socket_mode"
    id -nG "$USER" 2>/dev/null | tr ' ' '\n' | grep -Fxq docker && printf 'WARN  docker group membership is root-equivalent\n' || true
  else
    printf 'WARN  Docker socket is unavailable\n'
  fi
fi
if [[ -d "$HOME/.ssh" ]]; then
  ssh_mode="$(stat -c '%a' "$HOME/.ssh")"
  [[ "$ssh_mode" == "700" ]] && printf 'PASS  ~/.ssh mode 700\n' || printf 'WARN  ~/.ssh mode is %s, expected 700\n' "$ssh_mode"
fi
case ":$PATH:" in *":$HOME/.local/bin:"*) printf 'PASS  ~/.local/bin is on PATH\n' ;; *) printf 'WARN  ~/.local/bin is not on PATH\n' ;; esac
if [[ -d /etc/apt/sources.list.d ]]; then
  duplicates="$(awk '/^[[:space:]]*deb /{print} /^URIs:/{uri=$0} /^Suites:/{print uri " " $0}' /etc/apt/sources.list /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources 2>/dev/null | sed -E 's/[[:space:]]+/ /g' | sort | uniq -d || true)"
  [[ -z "$duplicates" ]] && printf 'PASS  no obvious duplicate APT repository entries\n' || printf 'WARN  duplicate APT entries: %s\n' "$duplicates"
fi
[[ -e /var/run/reboot-required ]] && printf 'WARN  reboot required\n' || printf 'PASS  no reboot marker\n'
printf 'INFO  GPU:\n%s\n' "$(detect_gpu_summary)"
printf 'INFO  Secure Boot: %s\n' "$(detect_secure_boot | tr '\n' ' ')"
if command_exists nvidia-smi; then
  if nvidia_info="$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>/dev/null)"; then
    printf 'INFO  NVIDIA GPU and driver: %s\n' "$nvidia_info"
  else
    printf 'WARN  NVIDIA utilities exist, but no active NVIDIA driver/GPU was reported\n'
  fi
fi
if command_exists prime-select; then printf 'INFO  PRIME: %s\n' "$(prime-select query 2>/dev/null || printf unknown)"; fi
