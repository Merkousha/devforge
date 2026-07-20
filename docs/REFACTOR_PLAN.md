# Modular Platform Refactor Plan

Updated: 2026-07-20

## Design constraints

- Preserve `install.sh`, existing profiles, doctor, report, and state-aware uninstall.
- Parse module metadata as data; never `source` or `eval` metadata files.
- Resolve and display the complete operation graph before running a handler.
- Keep dry-run and doctor read-only.
- Require explicit trust for third-party plugins and reject core-ID collisions.
- Migrate coarse scripts incrementally through compatibility handlers.

## Phases

### 1. Inspection and audit

- [x] Inspect all repository-controlled files.
- [x] Review privilege boundaries, downloads, removal paths, redaction, tests, and CI.
- [x] Write `docs/AUDIT_REPORT.md` with severity-ranked findings.
- [x] Record a fresh validation baseline (Bash syntax passed; optional tools were not
  installed on the clean host and are run later from isolated tooling).

### 2. Registry and state foundation

- [x] Define strict `module.conf` fields and value grammar.
- [x] Implement discovery, canonical aliases, collision rejection, and metadata checks.
- [x] Add state schema versioning and idempotent legacy migration.
- [x] Add directed dependency resolution, cycles, conflicts, and deterministic order.

### 3. CLI and planning

- [x] Add module-aware install, remove, update, verify, info, list, search,
  dependencies, status, plan, and sources commands.
- [x] Show dependencies, installed state, sources, files, sudo operations, session
  requirements, and estimates before execution.
- [x] Confirm once after an interactive plan; make dry-run print the same plan.
- [x] Add APT/Snap/Flatpak preferences and duplicate-application detection.

### 4. Module and profile migration

- [x] Register compatibility modules for existing behavior.
- [x] Split language, container, security, AI, editor, and desktop modules.
- [x] Convert every built-in profile to canonical module IDs only.
- [x] Add frontend, backend, dotnet, python, node, devops, AI, focused security, and
  desktop profiles.

### 5. Plugin and policy foundation

- [x] Discover explicitly enabled local plugins from XDG locations.
- [x] Validate plugin metadata, show provenance/trust, and confirm first use.
- [x] Add a sample plugin without remote download support.
- [x] Document package sources, plugin development, testing, and release process.

### 6. Quality and release

- [x] Expand Bats coverage for registry, graph, lifecycle, profile, preference, plugin,
  migration, merge, redaction, uninstall, interruption, and resume behavior.
- [x] Add Ubuntu 24.04/26.04 smoke coverage and host-level requirements.
- [x] Add changelog validation, checksums, SPDX JSON SBOM, and supported provenance.
- [x] Run syntax, ShellCheck, shfmt, Bats, markdownlint, yamllint, smoke tests, and a
  final security review.

## Progress log

- 2026-07-20: Completed repository-wide static inspection. The existing safety model
  is retained; primary gaps are implicit dependencies, coarse lifecycle scope, absent
  state schema, missing source-choice model, and no plugin trust boundary.
- 2026-07-20: Completed the modular registry, lifecycle CLI, profile migration,
  explicit plugin trust boundary, 43-test Bats suite, isolated lint toolchain, full
  legacy dry-run, module-plan smoke tests, and release artifact validation.
