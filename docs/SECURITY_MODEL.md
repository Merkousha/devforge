# Security Model

## Trust boundaries and sudo

The invoking user controls profiles and confirmations. Ubuntu and configured vendor
repositories provide packages. Upstream HTTPS endpoints provide selected artifacts.
The root boundary is crossed only by `run_as_root` for APT, vendor key/source files,
group membership, capabilities, and tracked removal. User runtimes, Go/Rust binaries,
fonts, and configuration remain user-owned.

## Supply chain

APT signatures and `Signed-By` constrain repository trust. Each vendor gets a dedicated
keyring. Direct assets are versioned and SHA-256 checked when upstream publishes a
hash. Remote installer scripts are downloaded, identified, optionally displayed, and
executed without root. TLS validation and package signature checks are never disabled.

## Privilege-sensitive features

The Docker group permits effective root access through the daemon. The Wireshark group
and `dumpcap` capabilities expose packet capture. These are opt-in and require logout
before new membership applies. No insecure registry is configured. NVIDIA drivers and
Secure Boot are diagnostics only.

## Secrets

The installer neither requests nor stores API keys, SSH private key material, VPN
subscriptions, browser data, passwords, or tokens. Authentication happens directly in
vendor tools. Reports contain versions and paths, apply redaction patterns, use mode
`0600`, and still require human review before publication.

## Authorized security tooling

Tools are installed but never pointed at a target. Operators must have ownership or
explicit authorization and must choose lawful rate, scope, and data handling. There
are no automatic Nuclei runs, exploit chains, or destructive defaults.
