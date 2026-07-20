# Repository Audit Report

Audit date: 2026-07-20

## Scope and method

This audit covered every project file outside Git internals: entry points, shared Bash
libraries, numbered installation scripts, profiles, manifests, configuration templates,
tests, documentation, generated-report handling, and GitHub workflows. The review used
static inspection, permission checks, focused searches for unsafe shell and credential
patterns, and the existing host-safe validation commands.

The existing implementation is a sound safety-oriented bootstrapper. It uses strict
Bash mode, narrowly scoped `sudo`, HTTPS downloads, dedicated APT keyrings, explicit
confirmation for privilege-sensitive changes, state-aware uninstall, and dry-run
helpers. The refactor should retain these controls while replacing implicit numbered
script behavior with validated module metadata and explicit lifecycle operations.

## Critical findings

No critical vulnerability was identified.

## High findings

### H-01: Installable units have no validated metadata or dependency graph

Profiles name coarse scripts directly. Dependencies such as `python ->
language-manager` and security Go tools -> `go` are ordering conventions rather than
machine-checked relationships. A targeted `--only python` run can therefore fail after
preflight instead of resolving its prerequisite. There is no cycle, conflict, or
missing-dependency detection.

Remediation: introduce a non-evaluated `module.conf` format, strict registry validation,
and deterministic graph resolution before any handler runs.

### H-02: Lifecycle operations are profile-wide or coarse-grained

`update` reruns installation with resume enabled, `verify` checks a fixed global command
list, and uninstall accepts only legacy script names. Individual tools such as `ffuf`,
Codex, or Trivy cannot be independently planned, installed, verified, updated, or
removed.

Remediation: make install, update, verify, remove, info, dependencies, status, and
sources module-aware while preserving legacy entry points.

### H-03: Several remote installers lack cryptographic artifact verification

The mise installer is signature-verified and Bruno is checksum-pinned, but the uv,
rustup, and Codex scripts are trusted through TLS and executed without a pinned digest
or signature. The Nerd Font checksum is optional. Interactive display is useful review
friction but is not a cryptographic control, and non-interactive mode omits it.

Remediation: record the exact source and verification policy per module; use an upstream
checksum/signature where available and clearly label TLS-only installers. Keep all such
execution unprivileged and never pipe downloads into a shell.

### H-04: Package source and application-channel conflicts are not modeled

Snap and Flatpak manifests exist only as inventory. The CLI has no explicit preference
flags and cannot detect duplicate application delivery through APT, Snap, or Flatpak.

Remediation: add validated source preferences and application-level conflict keys before
selecting an install handler.

## Medium findings

### M-01: State has no schema version or migration transaction

State is a useful set of mode-`0600` line and TSV files, but its layout is implicit.
Future module IDs and plugin provenance cannot be migrated or validated safely without
a schema marker and idempotent migration path.

### M-02: Plans do not precede mutation

Dry-run prints commands as handlers reach them, but there is no complete pre-install
plan covering dependencies, sources, files, privilege operations, session requirements,
or estimated size. Interactive execution consequently cannot confirm the complete plan
once before mutation.

### M-03: Coarse security and AI scripts couple unrelated failures

All security tools share one handler, as do all AI CLIs. A single failing tool can mark
the whole category failed, and resume cannot distinguish completed members. Optional
tools and authorization notices are not visible as registry data.

### M-04: Report version probing is not command-specific

`command_version` invokes every program with `--version`. This produces misleading
output for commands such as OpenSSH `ssh` and is not guaranteed to be side-effect-free
for arbitrary future plugin commands.

### M-05: VS Code settings are staged rather than safely merged

The module preserves the real settings file and creates a separate additive candidate.
This is safe, but it does not implement JSON-aware merge, extension groups, backup on
merge, or verification of resulting settings and fonts.

### M-06: Plugin trust boundaries are absent

There is no third-party discovery or execution today, which is safer than implicit
loading, but the requested extensibility needs explicit enablement, validation,
collision rejection, provenance display, and first-use confirmation.

### M-07: Release workflow lacks SBOM, provenance, and changelog validation

Actions are pinned and permissions are mostly constrained. Tagged releases create an
archive and SHA-256 checksum, but do not validate changelog/version consistency or
produce an SBOM/attestation. The release job uses broad `contents: write` for all its
steps rather than separating build from publish.

## Low findings

### L-01: Legacy module lookup depends on filenames and `find`

The two-digit filename convention is deterministic in profiles but is not an explicit
registry contract. Duplicate matching filenames would not be rejected.

### L-02: Allowed module/profile values are duplicated

Lists are repeated across `bootstrap.sh`, `uninstall.sh`, profiles, report, doctor, and
documentation. Drift is already visible between manifests and fixed verification lists.

### L-03: Generated report reveals workstation inventory by design

The report is correctly ignored and mode `0600`, and common secret forms are redacted.
It still contains hardware, package, repository, and filesystem metadata and therefore
requires the documented manual review before sharing.

### L-04: State updates are atomic per status file but not locked

Temporary-file replacement avoids partial writes for status transitions. Concurrent
CLI processes can nevertheless race and interleave inventory or event updates.

### L-05: Broad package upgrades are coupled to normal profiles

`system-update` runs `apt-get upgrade -y`. This is explicit and recoverable through APT,
but it expands the impact and duration of a workstation bootstrap and cannot be
represented accurately by the current planner.

## Improvement opportunities

- Treat profiles purely as ordered collections of canonical module IDs.
- Split core, language, security, AI, container, editor, and desktop concerns into
  independently verifiable modules.
- Keep legacy numbered scripts as compatibility adapters during incremental migration.
- Generate CLI listings, source tables, doctor targets, and documentation checks from
  the registry to prevent drift.
- Add module-scoped event state so partial failure and resume are observable.
- Add resource-aware Ollama recommendations without downloading models.
- Add Docker Buildx, Compose, daemon, socket, and disk-usage diagnostics.
- Test registry parsing, malformed metadata, graph behavior, profile expansion,
  plugin trust, state migration, source conflicts, JSON merge, and module uninstall.

## Existing controls to preserve

- Full installer rejects root execution and invokes `sudo` only through a helper.
- APT repositories use Deb822, HTTPS, dedicated keyrings, and `Signed-By`.
- Configuration conflicts are diffed, backed up, or preserved as candidates.
- Docker-group and packet-capture privileges require explicit confirmation.
- Security tooling never selects or scans a target.
- Dry-run avoids state and user-configuration mutation.
- Uninstall validates package names and filesystem paths against narrow allow-lists.
- Reports are redacted, ignored by Git, and written with mode `0600`.
- CI actions are pinned to full commit SHAs and default permissions are limited.

## Audit conclusion

The codebase does not need a safety rewrite. It needs a validated control plane around
the existing safe helpers: registry, graph resolver, lifecycle dispatcher, schema-aware
state, and trust-aware plugins. Migration should be incremental so old scripts remain
available until equivalent granular modules have tests and explicit metadata.
