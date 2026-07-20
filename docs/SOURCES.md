# Upstream Sources

Source methods were reviewed on 2026-07-20. Release maintenance must re-check these
pages before changing package names, signing keys, versions, or checksums.

| Component | Authoritative source | Repository policy |
| --- | --- | --- |
| Docker Engine | <https://docs.docker.com/engine/install/ubuntu/> | Docker HTTPS APT repository and dedicated keyring |
| Visual Studio Code | <https://code.visualstudio.com/docs/setup/linux> | Microsoft HTTPS APT repository and dedicated keyring |
| .NET on Ubuntu | <https://learn.microsoft.com/dotnet/core/install/linux-ubuntu-install> | Ubuntu feed; .NET 10 LTS on supported targets |
| mise | <https://mise.jdx.dev/installing-mise.html> | GPG-signed official installer, isolated verification keyring |
| uv | <https://docs.astral.sh/uv/getting-started/installation/> | Downloaded official unprivileged installer |
| Rust | <https://rustup.rs/> | Downloaded rustup installer, displayed interactively |
| Codex CLI | <https://developers.openai.com/codex/cli> | Official standalone installer downloaded before unprivileged execution; manual sign-in |
| Claude Code | <https://docs.anthropic.com/en/docs/claude-code/getting-started> | Official npm package through user-owned mise Node |
| Gemini CLI | <https://github.com/google-gemini/gemini-cli> | Official stable npm package through user-owned mise Node; manual sign-in |
| Ollama | <https://docs.ollama.com/linux> | Official installer is manual opt-in because it may alter services and GPU packages; no model download |
| Bruno | <https://github.com/usebruno/bruno/releases> | Versioned upstream `.deb` with published SHA-256 |
| Nerd Fonts | <https://github.com/ryanoasis/nerd-fonts/releases> | Versioned font archive; never redistributed |
| Security tools | Individual upstream module paths in `manifests/go-tools.txt` | User-owned `GOBIN`, pinned module versions |

Google Chrome uses Google's signed Linux repository. Firefox Developer Edition,
DBeaver, Burp Suite Community, Hiddify, lazygit, lazydocker, and testssl.sh remain
manual actions when the repository cannot establish a stable, signed, automatically
verifiable source matching the project's policy.

Effective signing, checksum, update, uninstall, support, and license values for every
module are available through `developer-bootstrap sources` and `info`.
