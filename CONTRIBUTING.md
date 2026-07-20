# Contributing

Open an issue before a broad behavioral change. Keep modules focused, idempotent, and
safe in dry-run mode. Never add credentials, binary releases, fonts, personal identity,
or unverified package sources.

Every Bash executable must start with `set -Eeuo pipefail`, install the shared error
trap, quote expansions, and use the shared `run`/`run_as_root` helpers for mutations.
Third-party repositories need an explanation, HTTPS transport, a dedicated keyring,
and `Signed-By`.

Run before submitting:

```bash
make format
make check
./install.sh --dry-run --profile full --non-interactive
```

Add an Unreleased changelog entry and tests for behavior changes. Pull requests should
be small enough to audit and must describe rollback implications.
