# Uninstall

Preview before removing anything:

```bash
bin/developer-bootstrap remove --dry-run containers/docker
./uninstall.sh --dry-run --module docker
./uninstall.sh --dry-run --all
```

The modular `remove` command rejects removal while an installed module still depends
on the target. Remove the dependent first, then the dependency; the displayed plan is
ordered in reverse dependency order. Legacy state remains supported by `uninstall.sh`.

Real uninstall requires confirmation. Package removal is limited to packages recorded
as absent before this project installed them. Repository paths must match the tracked
APT/keyring directories. Local symlink and font removal is allow-listed. Configuration
backups and GNOME values are restored only for `--all`, with confirmation.

The uninstall pass preserves source projects, unknown packages, existing language
runtimes, configuration candidates, backups, logs, and state so its actions remain
auditable. Remove retained state manually only after validating recovery.
