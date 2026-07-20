# developer-bootstrap

`developer-bootstrap` is a modular Ubuntu workstation package manager for software
development, DevOps, AI-assisted development, and authorized security testing. Its
validated module registry, plain-text metadata, explicit privilege boundaries, and
local state keep plans inspectable and lifecycle operations reversible.

> Security tools in this repository are for systems you own, labs, CTFs, defensive
> research, and targets for which you have explicit written authorization. The project
> installs tools but never starts a scan or chooses a target.

## Support

- Ubuntu 26.04 LTS on amd64 is the primary target.
- Ubuntu 24.04 LTS on amd64 is the compatibility target.
- GNOME settings require an active GNOME graphical session.
- NVIDIA handling is diagnostic-only; use Ubuntu Additional Drivers for changes.

## Quick start

Inspect before executing:

```bash
./install.sh --help
./install.sh --dry-run --profile developer --non-interactive
./install.sh --profile developer
```

Run as a normal user. The installer calls `sudo` only for package and system changes.
It rejects execution of the complete installer as root.

## Profiles

| Profile | Contents |
| --- | --- |
| `minimal` | Core CLI, Git/SSH, Zsh, Starship, tmux, fastfetch, font |
| `developer` | Minimal plus Docker, VS Code, mise languages, clients, utilities |
| `security` | Minimal plus Python/Go and authorized assessment tools |
| `full` | Developer and security profiles plus browsers, desktop, and AI CLIs |

Focused profiles are `frontend`, `backend`, `dotnet`, `python`, `node`, `devops`, `ai`,
`security-recon`, `security-web`, `security-api`, and `desktop`.

```bash
./install.sh --profile minimal
./install.sh --only docker,node,python
./install.sh --profile full --skip chrome,postman
./install.sh --resume --profile full
```

Unattended mode never replaces a conflicting configuration file. It writes a
`*.developer-bootstrap.new` candidate and records a manual action. Set Git identity
without embedding it in a profile:

```bash
DEVELOPER_BOOTSTRAP_GIT_NAME='Your Name' \
DEVELOPER_BOOTSTRAP_GIT_EMAIL='you@example.com' \
./install.sh --profile minimal --non-interactive
```

No identity, API key, token, SSH private key, VPN URI, or subscription URL belongs in
this repository or its logs.

## CLI

```bash
bin/developer-bootstrap install --profile developer
bin/developer-bootstrap plan docker python node
bin/developer-bootstrap install docker python node
bin/developer-bootstrap install security/recon
bin/developer-bootstrap install vscode --with angular,dotnet,docker
bin/developer-bootstrap update docker
bin/developer-bootstrap verify docker
bin/developer-bootstrap remove docker
bin/developer-bootstrap info ai/codex
bin/developer-bootstrap search security
bin/developer-bootstrap dependencies security/web
bin/developer-bootstrap sources
bin/developer-bootstrap doctor
bin/developer-bootstrap verify # legacy global verification
bin/developer-bootstrap report
bin/developer-bootstrap list --category security
bin/developer-bootstrap status docker
bin/developer-bootstrap ssh-key you@example.com
bin/developer-bootstrap update --profile developer
bin/developer-bootstrap uninstall --dry-run --all
```

The doctor command is read-only. Reports are written with mode `0600` and redact
common credential-bearing URL/query patterns. Review every report before sharing it.
Interactive module operations show the complete plan and ask once before mutation.
`--dry-run` shows the same plan and writes no state.

## Safety and supply chain

- Ubuntu packages are preferred.
- Vendor APT repositories use dedicated keyrings and `Signed-By`.
- Remote installers are downloaded first and are never piped into a privileged shell.
- Existing dotfiles are diffed and backed up before replacement.
- Docker group and Wireshark capture access require confirmation.
- Fonts and proprietary binaries are downloaded at install time and are not committed.
- Cleanup previews autoremove candidates before asking for confirmation.
- Local plugins must be explicitly enabled and trusted and cannot override core IDs.

See [the security model](docs/SECURITY_MODEL.md) and
[architecture](docs/ARCHITECTURE.md) for the full trust model. Auditors can review the
[upstream source registry](docs/SOURCES.md).
Package-channel rules are in [PACKAGE_SOURCE_POLICY.md](docs/PACKAGE_SOURCE_POLICY.md),
and the local extension API is in [PLUGIN_DEVELOPMENT.md](docs/PLUGIN_DEVELOPMENT.md).

## Customize, update, and verify

Edit a copied profile or the manifests under `manifests/`; see
[customization](docs/CUSTOMIZATION.md). Updates use the same idempotent modules:

```bash
bin/developer-bootstrap update --profile full
make check
```

For installation detail see [INSTALL.md](docs/INSTALL.md). For failures see
[TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).

## Uninstall

```bash
./uninstall.sh --dry-run --all
./uninstall.sh --module docker
./uninstall.sh --all
```

Only recorded packages, repositories, symlinks, generated directories, backups, and
GNOME values are eligible. Projects and unknown files are preserved. See
[UNINSTALL.md](docs/UNINSTALL.md).

## Project

Contributions follow [CONTRIBUTING.md](CONTRIBUTING.md) and the
[Code of Conduct](CODE_OF_CONDUCT.md). Security reports follow [SECURITY.md](SECURITY.md).
Released under the [MIT License](LICENSE).
