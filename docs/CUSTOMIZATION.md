# Customization

Copy `examples/custom-profile.conf`, choose space-separated module names from
`bin/developer-bootstrap list`, and keep it outside version control if it includes
machine-specific choices. Apply it explicitly:

```bash
source /path/to/my-profile.conf
./install.sh --only "${MODULES// /,}"
```

Built-in profile files contain module selection only.

Use canonical IDs from `developer-bootstrap list`; aliases are a CLI convenience.
Third-party modules belong in explicitly enabled plugins rather than the core profile
directory. See `PLUGIN_DEVELOPMENT.md` for the trust model.

Package and extension lists live under `manifests/`. Lines beginning with `#` and
blank lines are ignored. Pin upstream module versions and update the matching checksum
when changing release assets. Do not put identity, authentication material, private
repository URLs, or VPN configuration in a manifest.

Templates under `configs/` are candidates, not unconditional replacements. Merge the
generated `.developer-bootstrap.new` file after an unattended run. Use environment
variables for one-machine identity and opt-in behavior.
