# Changelog

All notable changes follow [Keep a Changelog](https://keepachangelog.com/) and this
project uses [Semantic Versioning](https://semver.org/).

## Unreleased

### Added

- Validated module registry with canonical hierarchical IDs, aliases, declarative
  lifecycle/source metadata, deterministic dependency resolution, cycle/conflict
  detection, and complete pre-operation plans.
- Module-aware install, remove, update, verify, info, list, search, dependencies,
  status, plan, and sources commands with source preference gates.
- Focused development, DevOps, AI, desktop, and authorized security profiles; granular
  security, AI, container, language, and editor modules.
- Explicit local plugin discovery, enablement, collision rejection, first-use trust,
  and a minimal sample plugin.
- State schema versioning, migration, removed-state tracking, package source policy,
  test strategy, release checklist, SPDX SBOM generation, and release attestations.
- Safe, modular installer with four profiles, strict CLI validation, dry-run, resume,
  and module failure isolation.
- Shared logging, platform detection, APT, download, configuration, state, and
  verification libraries.
- Ubuntu, vendor-repository, mise language, security, GNOME, health-check, report,
  and state-aware uninstall modules.
- Unit/integration tests, host-safe smoke checks, documentation, and GitHub workflows.

### Security

- Module metadata is parsed without `source` or `eval`; plugin handlers are path
  constrained and cannot silently replace core IDs or aliases.
- Security categories display authorized-use policy and never select or scan targets;
  AI modules never request credentials or download local models.
- Dedicated APT keyrings, HTTPS-only downloads, checksum verification where upstream
  publishes hashes, configuration backups, secret redaction, and explicit privilege
  confirmations.
