# Implementation Plan

## Baseline inspection

- Original baseline: empty workspace at
  `/home/merkousha/Projects/developer-bootstrap` before the first implementation.
- Host: Ubuntu 26.04 LTS (`resolute`), Linux 7.0, amd64.
- Target compatibility: Ubuntu 26.04 primary and Ubuntu 24.04 secondary.
- Initial tooling: Git is not installed. Implementation and validation therefore avoid
  assuming that developer tools already exist.
- Safety boundary: development-time checks must not install packages, invoke `sudo`,
  alter user configuration, or mutate desktop settings.

## Delivery phases

### 1. Repository foundation

- [x] Create the requested directory layout and community files.
- [x] Define formatting, linting, and editor policies.
- [x] Establish profiles and declarative tool manifests.

### 2. Runtime libraries

- [x] Implement structured logging and a reusable error trap.
- [x] Implement platform, hardware, session, and command detection.
- [x] Implement safe APT repository and package helpers.
- [x] Implement verified download helpers.
- [x] Implement configuration preview, backup, and non-interactive preservation.
- [x] Implement state, resume, inventory, and manual-action recording.
- [x] Implement verification and redaction helpers.

### 3. CLI and orchestration

- [x] Implement strict option validation for installer and uninstaller entry points.
- [x] Implement profiles, `--only`, `--skip`, dry-run, unattended, resume, and
  verbose modes.
- [x] Implement module isolation so optional failures are recorded without corrupting
  prior work.
- [x] Implement the `developer-bootstrap` subcommands.

### 4. Installation modules

- [x] Implement preflight and conservative system maintenance.
- [x] Implement the repeatable minimal profile.
- [x] Implement developer language, container, editor, database-client, and API tools.
- [x] Implement explicitly authorized security-testing tools without scan automation.
- [x] Implement optional browser, productivity, AI CLI, font, and GNOME modules.
- [x] Keep NVIDIA handling diagnostic-only.

### 5. Recovery and observability

- [x] Implement non-mutating health checks.
- [x] Generate a redacted Markdown report.
- [x] Implement state-aware, confirmation-gated uninstall and configuration restore.

### 6. Quality and release engineering

- [x] Add unit and integration Bats tests, including failure fixtures.
- [x] Add host-safe and container smoke tests.
- [x] Add least-privilege CI, security, and tagged-release workflows.
- [x] Run available local checks; explicitly report tools unavailable on the clean host.
- [x] Complete a safety, secret, URL, shell-pattern, and idempotency review.

## Verification gates

Each implementation phase must keep these host-safe commands working:

```bash
bash -n install.sh bootstrap.sh uninstall.sh bin/developer-bootstrap lib/*.sh scripts/*.sh
./install.sh --help
./install.sh --dry-run --profile full --non-interactive
bin/developer-bootstrap doctor
bin/developer-bootstrap report
./uninstall.sh --dry-run --all
```

When their dependencies are available, the final gate also runs:

```bash
make lint
make test
make smoke-test
make check
```

## Safety decisions

- The top-level process runs as the invoking user; only narrowly scoped package and
  system configuration commands use `sudo`.
- Third-party repositories use dedicated `/etc/apt/keyrings` keys and `signed-by`.
- Remote scripts are downloaded to temporary files, displayed or identified before
  execution where required, and never piped directly into a privileged shell.
- Existing configuration is compared and backed up before replacement. Unattended
  runs preserve conflicts as `*.developer-bootstrap.new`.
- Package, repository, symlink, backup, and GNOME changes are recorded before they
  become eligible for uninstall.
- Security tools are installed only; the project never selects or scans a target.
- Reports record metadata and versions, not secrets or personal file contents.

## Progress log

- 2026-07-20: Inspected the empty repository and Ubuntu 26.04 host; documented the
  non-mutating implementation and validation strategy.
- 2026-07-20: Completed the framework, all profiles, recovery/reporting, documentation,
  tests, and workflows. Local results: Bash syntax pass, ShellCheck pass, shfmt pass,
  markdownlint pass, yamllint pass, Bats 43/43 pass, full-profile legacy dry-run pass,
  modular plan smoke pass, and report/doctor/uninstall smoke pass. All optional test
  tools were run from isolated temporary directories rather than installed on the host.
