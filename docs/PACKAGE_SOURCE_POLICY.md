# Package Source Policy

## Preference order

1. Ubuntu official repository.
2. Vendor-signed APT repository with a dedicated keyring and `Signed-By`.
3. Official release artifact with a checksum or signature.
4. Official language package manager in a user-owned environment.
5. Snap or Flatpak only when justified and explicitly allowed.
6. Manual-only when no safe automated source meets the policy.

The default preference is APT. Users can select `--prefer apt`, `--prefer flatpak`, or
`--prefer snap`, and can reject channels with `--disable-snap` and
`--disable-flatpak`. A preference does not invent an unsupported distribution channel;
it selects among channels declared by a module. Existing Snap is never removed.

The registry rejects two selected modules that declare the same application identity,
which prevents duplicate APT, Snap, and Flatpak installations. It also rejects a
module whose required channel has been disabled.

## Per-module records

Every `modules/**/module.conf` has effective values for:

- authoritative `source` and `source_type`;
- `signing_method` and `checksum_policy`;
- `update_mechanism` and `uninstall_method`;
- `support_status` and `license_notes`.

Defaults are applied by the validated parser only when a module omits an ordinary
distribution-policy value. Source and lifecycle handlers are always required. Inspect
the effective record with:

```bash
developer-bootstrap info containers/docker
developer-bootstrap sources
developer-bootstrap sources ai/codex security/web/ffuf
```

## Source families

| Type | Verification | Update | Removal |
| --- | --- | --- | --- |
| Ubuntu APT | Ubuntu archive signatures | APT only-upgrade or idempotent handler | Tracked package removal |
| Vendor APT | Dedicated vendor keyring and `Signed-By` | Vendor APT repository | Tracked packages and repository files |
| Release | Pinned SHA-256/signature when published | Reviewed version and checksum change | Tracked artifact removal |
| Go/Cargo/npm | Official package index or upstream module, pinned where practical | Same user-owned package manager | Package-manager or tracked binary removal |
| Installer | Download first, execute unprivileged, document checksum limitations | Repeat official installer | Upstream or tracked removal |
| Manual | Human reviews official source and license | Human-controlled | Human-controlled |

TLS-only installers are explicitly labeled rather than described as checksum-verified.
No module disables TLS verification, uses `apt-key`, or pipes a download into a
privileged shell.
