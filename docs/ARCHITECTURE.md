# Architecture

## Module lifecycle

`bin/developer-bootstrap` loads validated `module.conf` files without evaluating them.
Aliases resolve to canonical hierarchical IDs. A guarded depth-first resolver detects
missing dependencies, cycles, conflicts, duplicates, and emits deterministic order.
The planner renders the graph, sources, files, privilege operations, session needs,
and estimates before handlers run.

`install.sh` and numbered scripts remain compatibility entry points. The four original
profiles are translated back to legacy script names there; the module CLI uses the new
registry for granular lifecycle operations. Legacy handlers are migrated incrementally
instead of duplicated.

## State management

Runtime state lives under `${XDG_STATE_HOME:-~/.local/state}/developer-bootstrap`.
Append-only inventories identify completed, skipped, and failed modules; packages,
repositories, backups, generated paths, manual actions, and changed GNOME values.
`--resume` consults the completed inventory. State files contain metadata, never
credentials or configuration contents.

Schema version 2 adds explicit migration events, canonical IDs, removed state, and
plugin trust records. Migration is idempotent and preserves the original inventories.

## Idempotency model

APT packages are queried with `dpkg-query`; commands and files are detected before
installation; state lines are unique; configuration templates are compared before
changes; symlinks are local and conditional; upstream tools use their repeatable
install/update interfaces. Modules avoid removing pre-existing runtimes or packages.

## Configuration backup model

An existing target is diffed. Interactive mode requires confirmation, then copies it
under the state backup tree before replacement. Unattended mode writes a suffixed
candidate and preserves the target. Backup inventory maps each original to its copy;
uninstall restores only after confirmation.

## Package source policy

Priority is Ubuntu, then official vendor repositories, then checksum-verified upstream
release assets. Vendor APT sources use Deb822, HTTPS, a key under `/etc/apt/keyrings`,
and `Signed-By`. The project never uses `apt-key`, disables TLS, or pipes a remote
script into a privileged shell. Unsupported or unverifiable sources become documented
manual actions.

Source preferences are policy inputs, not arbitrary fallbacks. Disabled channels are
rejected, and modules declaring the same application identity cannot coexist in one
plan.

## Plugin boundary

Only plugin names listed in `plugins.enabled` are discovered. Plugin metadata must use
relative local handlers, cannot collide with core IDs/aliases, and requires recorded
first-use trust. Remote plugin download is intentionally absent.

## Error handling and verification

Every Bash script uses strict mode and a trap that reports script, line, command, and
exit status. Module processes isolate optional failures. Doctor checks are read-only;
the report summarizes versions, state, backup paths, and session requirements while
redacting common secret patterns.
