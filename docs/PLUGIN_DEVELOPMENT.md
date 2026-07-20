# Plugin Development

Plugins extend the local registry; this release does not download plugins remotely.
The supported roots are:

```text
~/.config/developer-bootstrap/plugins/<plugin>/
~/.local/share/developer-bootstrap/plugins/<plugin>/
```

A plugin is discovered only when its exact directory name appears on its own line in
`~/.config/developer-bootstrap/plugins.enabled`. Discovery does not grant execution
trust. The first real handler invocation shows the plugin name and source path and asks
for confirmation; accepted trust is recorded in mode-`0600` state. Non-interactive
execution refuses an untrusted plugin.

## Layout

```text
example-plugin/
└── modules/
    └── hello/
        ├── module.conf
        └── handler.sh
```

Copy `examples/plugins/example-plugin` into one supported root to try the sample. Add
`example-plugin` to `plugins.enabled`, run `developer-bootstrap info plugin/hello`, and
then invoke it interactively.

Plugin metadata uses the core `module.conf` format, but every lifecycle field must use
`plugin:<relative-path>`. Absolute paths and `..` are rejected. The handler receives
`DB_PLUGIN_MODULE_ID` and `DB_PLUGIN_OPERATION`. It must use strict Bash mode, remain
idempotent, honor `DB_DRY_RUN`, avoid credentials, and never assume root.

Plugins cannot override a core ID or alias. Duplicate plugin IDs and aliases fail the
entire registry load visibly. Enabling and trusting a plugin are separate deliberate
actions; deleting either record disables future execution without deleting plugin data.
