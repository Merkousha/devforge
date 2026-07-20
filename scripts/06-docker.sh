#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header docker "Installing Docker Engine from Docker's signed Ubuntu repository"
detect_os
for conflicting_package in docker.io docker-compose docker-compose-v2 docker-doc podman-docker containerd runc; do
  if apt_is_installed "$conflicting_package"; then
    state_manual_action "Review and explicitly remove Docker-conflicting package '$conflicting_package' before installing Docker CE"
    die "Docker conflict detected: $conflicting_package is installed; it will not be removed automatically"
  fi
done
source_definition="Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $DB_OS_CODENAME
Components: stable
Architectures: $DB_ARCH
Signed-By: __KEYRING__"
apt_add_deb822_repository docker https://download.docker.com/linux/ubuntu/gpg /etc/apt/keyrings/docker.gpg "$source_definition"
apt_update
apt_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
if [[ "$DB_DRY_RUN" != "1" ]]; then
  verify_command docker
  docker compose version
  systemctl is-active --quiet docker || log_warn "Docker installed but the service is not active"
fi
if id -nG "$USER" 2>/dev/null | tr ' ' '\n' | grep -Fxq docker; then
  log_warn "$USER already belongs to the root-equivalent docker group"
elif ! is_skipped docker-group; then
  log_warn "Membership in the docker group is effectively root-equivalent."
  if confirm "Add $USER to the docker group?" no; then
    run_as_root usermod -aG docker "$USER"
    state_set logout-required yes
  else
    state_manual_action "Use sudo for Docker or explicitly add $USER to the root-equivalent docker group"
  fi
fi
if ! is_skipped docker-hello-world && confirm "Download and run Docker hello-world?" no; then run docker run --rm hello-world; fi
