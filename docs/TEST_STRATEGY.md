# Test Strategy

## Test layers

- Unit tests validate metadata parsing, malformed input rejection, graph ordering,
  cycles, conflicts, redaction, state migration, source gates, and JSON merging.
- Integration tests exercise every module CLI lifecycle, profile expansion, legacy
  entry points, partial failure/resume, plugin trust, and state-aware removal.
- Host-safe smoke tests run syntax checks, help, planning, full dry-run, doctor, report,
  and uninstall preview without package installation.
- CI runs the quality suite and unprivileged smoke tests on Ubuntu 24.04 and 26.04
  containers.

## Safety invariants

Tests use temporary `HOME` and `XDG_STATE_HOME` directories. Mutation tests replace
APT, `sudo`, and package probes with fixtures. Dry-run tests snapshot the temporary home
and assert that no file was created. No test invokes a security tool against a target,
downloads an AI model, changes groups, edits GNOME, or performs a real package install.

## Host-level checks

Container CI cannot reliably validate GNOME schemas, systemd Docker activation, logout
group refresh, Secure Boot, GPU drivers, packet-capture capabilities, or rootless
Docker. Release candidates require a disposable Ubuntu 24.04 and Ubuntu 26.04 host for
those checks. Operators must use owned systems and never supply a network target.

## Commands

```bash
make test
make lint
make smoke-test
make check
```

Tests must remain deterministic, offline by default, and compatible with Bats shipped
by both supported Ubuntu releases.
