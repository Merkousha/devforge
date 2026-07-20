# Installation

## Prerequisites

Use an amd64 installation of Ubuntu 24.04 or 26.04 with internet access, at least
5 GiB of free disk space, and a regular account with `sudo` access. A graphical GNOME
session is required only for the optional GNOME module.

## Review and run

```bash
bash -n install.sh bootstrap.sh lib/*.sh scripts/*.sh
./install.sh --dry-run --non-interactive --profile full
./install.sh --profile developer
bin/developer-bootstrap plan --profile backend
bin/developer-bootstrap install docker python node
```

The first real package operation may prompt for the sudo password. Interactive config
changes show a diff and ask before backup/replacement. Docker group membership,
non-root capture, changing the login shell, and desktop settings are separate choices.
The read-only safety preflight is always included with `--only` and cannot be skipped;
failure aborts the run before installation modules execute.

Resume an interrupted run with the same profile and `--resume`. Failed modules remain
visible in state and the final report; successfully completed independent modules are
not rolled back.

Environment controls include `DEVELOPER_BOOTSTRAP_GIT_NAME`,
`DEVELOPER_BOOTSTRAP_GIT_EMAIL`, `DEVELOPER_BOOTSTRAP_GENERATE_SSH_KEY=1`,
`DEVELOPER_BOOTSTRAP_CHANGE_SHELL=1`, `DEVELOPER_BOOTSTRAP_POSTMAN=1`, and optional
pinned asset checksums documented in the corresponding module.

## Docker operations

The Docker module uses Docker's official signed APT repository and never enables an
insecure registry. Joining the `docker` group is optional and root-equivalent; rootless
Docker is the safer alternative when its limitations fit the workload. Images, build
cache, volumes, and JSON logs can consume substantial storage. Configure daemon log
rotation deliberately and inspect `docker system df` before cleanup. Never automate
`docker system prune --volumes`; it can remove recoverable but valuable data.

Doctor checks the daemon, Compose, Buildx, disk usage, socket ownership, and
root-equivalent group membership.
