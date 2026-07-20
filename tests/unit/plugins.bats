#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() {
  make_test_home
  plugin_root="$TEST_HOME/config/developer-bootstrap/plugins/example-plugin"
  mkdir -p "$(dirname "$plugin_root")"
  cp -R "$PROJECT_ROOT/examples/plugins/example-plugin" "$plugin_root"
  printf 'example-plugin\n' >"$TEST_HOME/config/developer-bootstrap/plugins.enabled"
}
teardown() { remove_test_home; }

@test "enabled plugin is visible but untrusted non-interactive use is refused" {
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/config" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_NON_INTERACTIVE=1 bash -c 'source "$DB_ROOT/lib/handlers.sh"; registry_load; state_init; plugin_require_trust plugin/hello'
  [ "$status" -ne 0 ]
  [[ "$output" == *"has not been trusted"* ]]
  [ ! -s "$TEST_HOME/state/developer-bootstrap/trusted-plugins" ]
}

@test "pre-trusted plugin handler executes from its declared path" {
  mkdir -p "$TEST_HOME/state/developer-bootstrap"
  printf 'example-plugin\n' >"$TEST_HOME/state/developer-bootstrap/trusted-plugins"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/config" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_NON_INTERACTIVE=1 bash -c 'source "$DB_ROOT/lib/handlers.sh"; registry_load; state_init; module_handler_execute plugin/hello install'
  [ "$status" -eq 0 ]
  [[ "$output" == *"sample plugin: module=plugin/hello operation=install"* ]]
}

@test "plugin cannot override a core module" {
  sed -i 's#id=plugin/hello#id=core/base#' "$plugin_root/modules/hello/module.conf"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_CONFIG_HOME="$TEST_HOME/config" DB_ROOT="$PROJECT_ROOT" bash -c 'source "$DB_ROOT/lib/registry.sh"; registry_load'
  [ "$status" -ne 0 ]
  [[ "$output" == *"Module ID collision"* ]]
}
