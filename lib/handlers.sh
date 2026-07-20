#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
# shellcheck source=lib/registry.sh
source "$DB_ROOT/lib/registry.sh"

module_commands_verify() {
  local id="$1" command_name failed=0
  for command_name in $(metadata_value "$id" commands); do
    verify_command "$command_name" || failed=1
  done
  if [[ "$id" == containers/docker ]] && command_exists docker; then
    docker compose version >/dev/null 2>&1 || {
      printf 'MISS  docker compose plugin\n'
      failed=1
    }
    docker buildx version >/dev/null 2>&1 || {
      printf 'MISS  docker buildx plugin\n'
      failed=1
    }
  fi
  if [[ "$id" == editors/vscode ]] && command_exists code; then
    code --list-extensions >/dev/null 2>&1 || {
      printf 'MISS  VS Code extension inventory\n'
      failed=1
    }
    if [[ -f "$HOME/.config/Code/User/settings.json" ]] && command_exists jq; then
      jq -e . "$HOME/.config/Code/User/settings.json" >/dev/null || {
        printf 'FAIL  VS Code settings JSON\n'
        failed=1
      }
    fi
    command_exists fc-match && fc-match 'JetBrainsMono Nerd Font' >/dev/null 2>&1 || printf 'WARN  developer font unavailable\n'
  fi
  return "$failed"
}

module_install_apt() {
  local id="$1"
  # Intentional word splitting: package names are validated registry data.
  # shellcheck disable=SC2046
  apt_install $(metadata_value "$id" packages)
}

module_update_apt() {
  local id="$1" package packages=()
  for package in $(metadata_value "$id" packages); do
    [[ "$package" =~ ^[a-z0-9][a-z0-9+.-]*$ ]] || die "Unsafe package name in $id"
    packages+=("$package")
  done
  ((${#packages[@]})) || return 0
  apt_update
  run_as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --only-upgrade -- "${packages[@]}"
}

module_install_go() {
  local id="$1" artifact command_name mise_bin
  artifact="$(metadata_value "$id" artifact)"
  command_name="$(metadata_value "$id" commands)"
  [[ "$artifact" =~ ^github\.com/[A-Za-z0-9._/-]+@v[0-9][A-Za-z0-9.+-]*$ ]] || die "Unsafe Go module for $id"
  mise_bin="$(command -v mise 2>/dev/null || printf '%s' "$HOME/.local/bin/mise")"
  [[ "$DB_DRY_RUN" == "1" || -x "$mise_bin" ]] || die "mise/Go is required for $id"
  run mkdir -p "$HOME/.local/bin"
  run env GOBIN="$HOME/.local/bin" "$mise_bin" exec go@latest -- go install "$artifact"
  [[ "$DB_DRY_RUN" == "1" ]] || state_record_installed "go"$'\t'"$id"$'\t'"$HOME/.local/bin/$command_name"
}

module_install_cargo() {
  local id="$1" artifact crate version cargo_bin
  artifact="$(metadata_value "$id" artifact)"
  [[ "$artifact" =~ ^([a-z0-9_-]+)@([0-9][A-Za-z0-9.+-]*)$ ]] || die "Unsafe Cargo artifact for $id"
  crate="${BASH_REMATCH[1]}"
  version="${BASH_REMATCH[2]}"
  cargo_bin="$(command -v cargo 2>/dev/null || printf '%s' "$HOME/.cargo/bin/cargo")"
  [[ "$DB_DRY_RUN" == "1" || -x "$cargo_bin" ]] || die "Rust/Cargo is required for $id"
  run "$cargo_bin" install --locked "$crate" --version "$version"
  [[ "$DB_DRY_RUN" == "1" ]] || state_record_installed "cargo"$'\t'"$id"$'\t'"$crate"
}

module_install_npm() {
  local id="$1" artifact mise_bin
  artifact="$(metadata_value "$id" artifact)"
  [[ "$artifact" =~ ^@[a-z0-9._-]+/[a-z0-9._-]+(@latest)?$ ]] || die "Unsafe npm artifact for $id"
  mise_bin="$(command -v mise 2>/dev/null || printf '%s' "$HOME/.local/bin/mise")"
  [[ "$DB_DRY_RUN" == "1" || -x "$mise_bin" ]] || die "mise/Node.js is required for $id"
  run "$mise_bin" exec node@lts -- npm install --global "$artifact"
  [[ "$DB_DRY_RUN" == "1" ]] || state_record_installed "npm"$'\t'"$id"$'\t'"${artifact%@latest}"
}

module_install_codex() {
  local installer_url="https://chatgpt.com/codex/install.sh" temp_dir codex_path
  command_exists codex && return 0
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    download_file "$installer_url" "<temporary-file>/codex-install.sh"
    printf '[dry-run] review and execute the official Codex installer as the current user\n'
    return 0
  fi
  temp_dir="$(mktemp -d)"
  trap 'rm -rf -- "$temp_dir"' RETURN
  download_file "$installer_url" "$temp_dir/codex-install.sh"
  log_warn "OpenAI publishes this installer over TLS without a detached checksum in the referenced quickstart"
  [[ "$DB_NON_INTERACTIVE" == "1" ]] || sed -n '1,160p' "$temp_dir/codex-install.sh"
  run sh "$temp_dir/codex-install.sh"
  codex_path="$(command -v codex 2>/dev/null || true)"
  if [[ "$codex_path" == "$HOME/.local/bin/codex" && -f "$codex_path" ]]; then
    state_record_installed "file"$'\t'"ai/codex"$'\t'"$codex_path"
  fi
  trap - RETURN
  rm -rf -- "$temp_dir"
}

module_install_ollama() {
  local mem_gib cpus disk_gib gpu installer_url temp_dir
  mem_gib="$(awk '/MemTotal/{printf "%d", $2/1048576}' /proc/meminfo)"
  cpus="$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf 1)"
  disk_gib="$(df -Pk "$HOME" | awk 'NR==2{printf "%d", $4/1048576}')"
  gpu="$(detect_gpu_summary | head -n 1)"
  printf 'Local AI resources: RAM=%s GiB CPU=%s disk-free=%s GiB GPU=%s\n' "$mem_gib" "$cpus" "$disk_gib" "$gpu"
  ((mem_gib >= 8 && disk_gib >= 20)) || log_warn "Local models are not recommended with less than 8 GiB RAM or 20 GiB free disk"
  state_manual_action "Choose and download Ollama models manually after checking their RAM, GPU, and disk requirements"
  command_exists ollama && return 0
  installer_url="https://ollama.com/install.sh"
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    download_file "$installer_url" "<temporary-file>/ollama-install.sh"
    printf '[dry-run] review and execute the official Ollama installer; no model is downloaded\n'
    return 0
  fi
  temp_dir="$(mktemp -d)"
  trap 'rm -rf -- "$temp_dir"' RETURN
  download_file "$installer_url" "$temp_dir/ollama-install.sh"
  [[ "$DB_NON_INTERACTIVE" == "1" ]] || sed -n '1,160p' "$temp_dir/ollama-install.sh"
  if [[ "${DEVELOPER_BOOTSTRAP_OLLAMA_ALLOW_INSTALLER:-0}" != 1 ]]; then
    log_warn "Ollama's current installer may create users/services and install GPU driver packages; automatic execution is disabled"
    state_manual_action "Review Ollama's installer and rerun with DEVELOPER_BOOTSTRAP_OLLAMA_ALLOW_INSTALLER=1 only if its system and GPU changes are acceptable"
    return 0
  fi
  if [[ "$DB_ASSUME_YES" != 1 ]]; then
    confirm "Execute Ollama's installer? It may create a service and install GPU driver packages; no model will be downloaded." no || return 0
  fi
  run sh "$temp_dir/ollama-install.sh"
  trap - RETURN
  rm -rf -- "$temp_dir"
}

module_remove_tracked() {
  local id="$1" kind module item command_name mise_bin target disposition expected_checksum current_checksum
  local name source_file keyring source_status key_status backup normalized
  if [[ ! -s "$DB_STATE_DIR/installed.tsv" ]]; then
    log_info "No tracked artifacts for $id"
  else
    while IFS=$'\t' read -r kind module item; do
      [[ "$module" == "$id" ]] || continue
      case "$kind" in
        apt) [[ "$item" =~ ^[a-z0-9][a-z0-9+.-]*$ ]] && run_as_root env DEBIAN_FRONTEND=noninteractive apt-get remove -y -- "$item" ;;
        snap) [[ "$item" =~ ^[a-z0-9][a-z0-9+.-]*$ ]] && run_as_root snap remove "$item" ;;
        npm)
          [[ "$item" =~ ^@[a-z0-9._-]+/[a-z0-9._-]+$ ]] || continue
          mise_bin="$(command -v mise 2>/dev/null || printf '%s' "$HOME/.local/bin/mise")"
          run "$mise_bin" exec node@lts -- npm uninstall --global "$item"
          ;;
        go)
          command_name="$(metadata_value "$id" commands)"
          [[ "$item" == "$HOME/.local/bin/$command_name" && -f "$item" ]] && run rm -- "$item"
          ;;
        cargo) run "$(command -v cargo 2>/dev/null || printf '%s' "$HOME/.cargo/bin/cargo")" uninstall "$item" ;;
        symlink | file)
          normalized="$(realpath -m -s -- "$item")"
          [[ "$normalized" == "$item" && "$item" == "$HOME/.local/bin/"* && (-f "$item" || -L "$item") ]] && run rm -- "$item"
          ;;
        directory)
          normalized="$(realpath -m -s -- "$item")"
          if [[ "$id" == desktop/fonts && "$normalized" == "$HOME/.local/share/fonts/JetBrainsMonoNerdFont" && -d "$normalized" ]]; then
            run rm -rf -- "$normalized"
          fi
          ;;
        *) log_warn "Preserving unsupported tracked artifact type '$kind' for $id" ;;
      esac
    done <"$DB_STATE_DIR/installed.tsv"
  fi
  if [[ -s "$DB_STATE_DIR/repositories.tsv" ]]; then
    while IFS=$'\t' read -r module name source_file keyring source_status key_status; do
      [[ "$module" == "$id" ]] || continue
      if [[ "$source_status" == created && "$source_file" =~ ^/etc/apt/sources\.list\.d/[A-Za-z0-9][A-Za-z0-9._-]*\.sources$ ]]; then
        run_as_root rm -f -- "$source_file"
      fi
      if [[ "$key_status" == created && "$keyring" =~ ^/etc/apt/keyrings/[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        run_as_root rm -f -- "$keyring"
      fi
    done <"$DB_STATE_DIR/repositories.tsv"
  fi
  if [[ -s "$DB_STATE_DIR/configs.tsv" ]]; then
    while IFS=$'\t' read -r module target disposition expected_checksum; do
      [[ "$module" == "$id" ]] || continue
      normalized="$(realpath -m -s -- "$target")"
      [[ "$normalized" == "$target" && "$target" == "$HOME/"* && -f "$target" ]] || continue
      [[ "$disposition" != replaced ]] || continue
      current_checksum="$(sha256sum "$target" | awk '{print $1}')"
      if [[ "$current_checksum" == "$expected_checksum" ]]; then
        run rm -- "$target"
      else
        log_warn "Preserving user-modified configuration: $target"
      fi
    done < <(tac "$DB_STATE_DIR/configs.tsv")
  fi
  if [[ -s "$DB_STATE_DIR/backups.tsv" ]]; then
    while IFS=$'\t' read -r module target backup; do
      [[ "$module" == "$id" ]] || continue
      normalized="$(realpath -m -s -- "$backup")"
      [[ "$normalized" == "$backup" && "$backup" == "$DB_STATE_DIR/backups/"* && -e "$backup" ]] || continue
      if [[ "$target" == "$HOME/"* ]]; then
        run cp -aT -- "$backup" "$target"
      elif [[ "$target" =~ ^/etc/apt/(sources\.list\.d|keyrings)/[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        run_as_root cp --preserve=mode,timestamps -- "$backup" "$target"
      fi
    done < <(tac "$DB_STATE_DIR/backups.tsv")
  fi
  if [[ "$id" == desktop/gnome && -s "$DB_STATE_DIR/gnome/settings.tsv" ]] && command_exists gsettings; then
    while IFS=$'\t' read -r schema key value; do run gsettings set "$schema" "$key" "$value"; done <"$DB_STATE_DIR/gnome/settings.tsv"
  fi
  state_mark removed "$id"
}

plugin_require_trust() {
  local id="$1" plugin trust_file
  plugin="${DB_PLUGIN_NAME[$id]}"
  trust_file="$DB_STATE_DIR/trusted-plugins"
  [[ -n "$plugin" ]] || return 0
  if [[ -f "$trust_file" ]] && grep -Fxq -- "$plugin" "$trust_file"; then return 0; fi
  printf 'Plugin %s module %s comes from %s\n' "$plugin" "$id" "${DB_MODULE_PATH[$id]}"
  [[ "$DB_NON_INTERACTIVE" != "1" ]] || die "Plugin $plugin has not been trusted; run interactively once"
  confirm "Trust and execute local plugin '$plugin'?" no || die "Plugin trust declined"
  state_add_unique "$trust_file" "$plugin"
}

builtin_handler_execute() {
  local name="$1" id="$2" operation="$3" artifact script
  case "$name:$operation" in
    noop:*) return 0 ;;
    verify:*) module_commands_verify "$id" ;;
    apt:install) module_install_apt "$id" ;;
    apt:update) module_update_apt "$id" ;;
    go:install | go:update) module_install_go "$id" ;;
    cargo:install | cargo:update) module_install_cargo "$id" ;;
    npm:install | npm:update) module_install_npm "$id" ;;
    codex:install | codex:update) module_install_codex ;;
    ollama:install | ollama:update) module_install_ollama ;;
    manual:install | manual:update)
      state_manual_action "$(metadata_value "$id" description): $(metadata_value "$id" source)"
      log_warn "$id is manual-only; no software was installed"
      ;;
    legacy:install | legacy:update)
      artifact="$(metadata_value "$id" artifact)"
      [[ "$artifact" =~ ^[0-9][0-9]-[a-z0-9-]+\.sh$ && -x "$DB_ROOT/scripts/$artifact" ]] || die "Invalid legacy handler for $id"
      script="$DB_ROOT/scripts/$artifact"
      bash "$script"
      if [[ "$operation" == update && -n "$(metadata_value "$id" packages)" ]]; then
        module_update_apt "$id"
      fi
      ;;
    remove:uninstall) module_remove_tracked "$id" ;;
    *) die "Handler '$name' does not support $operation for $id" ;;
  esac
}

module_handler_execute() {
  local id="$1" operation="$2" handler kind value relative
  handler="$(metadata_value "$id" "${operation}_handler")"
  kind="${handler%%:*}"
  value="${handler#*:}"
  if [[ "$kind" == builtin ]]; then
    builtin_handler_execute "$value" "$id" "$operation"
  else
    plugin_require_trust "$id"
    relative="$value"
    DB_PLUGIN_MODULE_ID="$id" DB_PLUGIN_OPERATION="$operation" \
      bash "${DB_MODULE_PATH[$id]}/$relative"
  fi
}

install_err_trap
