#!/usr/bin/env bash
set -Eeuo pipefail
DB_ROOT="${DB_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
export DB_ROOT
# shellcheck source=lib/module.sh
source "$DB_ROOT/lib/module.sh"
module_header gnome "Applying supported GNOME settings with restoration state"
if [[ "$DB_DRY_RUN" != "1" ]] && ! has_graphical_session; then
  log_warn "No active GNOME graphical session; skipping desktop settings"
  state_manual_action "Run './install.sh --only gnome' inside a GNOME session"
  exit 0
fi
if [[ "$DB_DRY_RUN" != "1" ]] && ! confirm "Apply the documented GNOME preferences?" no; then
  log_info "GNOME changes declined"
  exit 0
fi
set_gnome() {
  local schema="$1" key="$2" value="$3" old_value
  if [[ "$DB_DRY_RUN" != "1" ]] && ! gsettings list-keys "$schema" 2>/dev/null | grep -Fxq "$key"; then
    log_warn "GNOME key unavailable: $schema $key"
    return 0
  fi
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    printf '[dry-run] gsettings set %q %q %q\n' "$schema" "$key" "$value"
    return 0
  fi
  old_value="$(gsettings get "$schema" "$key")"
  state_add_unique "$DB_STATE_DIR/gnome/settings.tsv" "$schema"$'\t'"$key"$'\t'"$old_value"
  run gsettings set "$schema" "$key" "$value"
}

set_gnome_if_empty() {
  local schema="$1" key="$2" value="$3" current
  if [[ "$DB_DRY_RUN" == "1" ]]; then
    printf '[dry-run] set %s %s to %s only if currently empty\n' "$schema" "$key" "$value"
    return 0
  fi
  gsettings list-keys "$schema" 2>/dev/null | grep -Fxq "$key" || return 0
  current="$(gsettings get "$schema" "$key")"
  if [[ "$current" == "@as []" || "$current" == "[]" ]]; then
    set_gnome "$schema" "$key" "$value"
  else
    log_info "Preserving existing GNOME shortcut: $schema $key = $current"
  fi
}
set_gnome org.gnome.desktop.interface color-scheme "'prefer-dark'"
set_gnome org.gnome.desktop.interface accent-color "'blue'"
set_gnome org.gnome.settings-daemon.plugins.color night-light-enabled true
set_gnome org.gnome.settings-daemon.plugins.color night-light-schedule-automatic true
set_gnome org.gnome.desktop.calendar show-weekdate true
set_gnome org.gnome.desktop.interface show-battery-percentage true
set_gnome org.gnome.shell.extensions.dash-to-dock click-action "'minimize'"
set_gnome_if_empty org.gnome.desktop.wm.keybindings switch-to-workspace-left "['<Super>Page_Up']"
set_gnome_if_empty org.gnome.desktop.wm.keybindings switch-to-workspace-right "['<Super>Page_Down']"
set_gnome_if_empty org.gnome.settings-daemon.plugins.media-keys terminal "['<Primary><Alt>t']"
if [[ "$DB_DRY_RUN" == "1" ]]; then
  printf '[dry-run] enable fractional scaling without replacing other Mutter experimental features\n'
else
  mutter_features="$(gsettings get org.gnome.mutter experimental-features 2>/dev/null || printf unavailable)"
  if [[ "$mutter_features" == *"scale-monitor-framebuffer"* ]]; then
    log_info "Fractional scaling support is already enabled"
  elif [[ "$mutter_features" == "@as []" || "$mutter_features" == "[]" ]]; then
    set_gnome org.gnome.mutter experimental-features "['scale-monitor-framebuffer']"
  else
    log_warn "Preserving existing Mutter experimental features: $mutter_features"
    state_manual_action "Enable fractional scaling manually because Mutter experimental-features was non-empty"
  fi
fi
