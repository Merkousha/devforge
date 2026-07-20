#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header language-manager "Installing mise from its official GPG-signed installer"
mise_bin="$(command -v mise 2>/dev/null || printf '%s' "$HOME/.local/bin/mise")"
if [[ ! -x "$mise_bin" ]]; then
  installer_url="https://mise.jdx.dev/install.sh.sig"
  signing_key="24853EC9F655CE80B48E6C3A8B81C9D17413A06D"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    download_file "$installer_url" "<temporary-file>/mise-install.sh.sig"
    printf '[dry-run] import mise signing key %s into an isolated keyring\n' "$signing_key"
    printf '[dry-run] verify, review, and execute mise installer as the current user\n'
  else
    temp_dir="$(mktemp -d)"
    trap 'rm -rf -- "$temp_dir"' EXIT
    mkdir -m 700 "$temp_dir/gnupg"
    download_file "$installer_url" "$temp_dir/mise-install.sh.sig"
    gpg --batch --homedir "$temp_dir/gnupg" --keyserver hkps://keys.openpgp.org --recv-keys "$signing_key"
    imported_fingerprint="$(gpg --batch --homedir "$temp_dir/gnupg" --with-colons --fingerprint "$signing_key" | awk -F: '$1=="fpr"{print $10; exit}')"
    [[ "$imported_fingerprint" == "$signing_key" ]] || die "Unexpected mise signing key fingerprint"
    gpg --batch --homedir "$temp_dir/gnupg" --decrypt --output "$temp_dir/mise-install.sh" "$temp_dir/mise-install.sh.sig"
    log_info "Verified official mise installer with release key $signing_key"
    if [[ "$DB_NON_INTERACTIVE" != "1" ]]; then
      sed -n '1,160p' "$temp_dir/mise-install.sh"
      confirm "Execute the displayed mise installer as $USER?" no || exit 0
    fi
    run env MISE_INSTALL_PATH="$HOME/.local/bin/mise" sh "$temp_dir/mise-install.sh"
  fi
fi
if [[ ! -e "$HOME/.config/mise/config.toml" ]]; then
  install_config "$DB_ROOT/configs/mise/config.toml" "$HOME/.config/mise/config.toml"
  state_set mise-config-owned yes
else
  log_info "Existing mise configuration preserved; no global versions were forced"
  state_manual_action "Review configs/mise/config.toml and merge desired tools into the existing mise configuration"
fi
if [[ "$DB_DRY_RUN" != "1" && -x "$mise_bin" ]]; then state_record_version mise "$("$mise_bin" --version | head -n 1)"; fi
