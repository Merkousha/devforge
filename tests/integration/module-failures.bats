#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "failed dependency skips dependent module and records both states" {
  write_test_module "$TEST_HOME/modules" prerequisite
  write_test_module "$TEST_HOME/modules" dependent prerequisite
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_MODULES_DIR="$TEST_HOME/modules" DB_DISABLE_PLUGINS=1 bash -c '
    source "$DB_ROOT/lib/module-cli.sh"
    registry_load
    resolve_modules dependent
    state_init
    module_handler_execute() { [[ "$1" != prerequisite ]]; }
    module_execute_order install
  '
  [ "$status" -ne 0 ]
  grep -Fxq prerequisite "$TEST_HOME/state/developer-bootstrap/failed"
  grep -Fxq dependent "$TEST_HOME/state/developer-bootstrap/skipped"
}

@test "resume after partial failure preserves success and retries failure" {
  write_test_module "$TEST_HOME/modules" good
  write_test_module "$TEST_HOME/modules" retry
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_MODULES_DIR="$TEST_HOME/modules" DB_DISABLE_PLUGINS=1 bash -c '
    source "$DB_ROOT/lib/module-cli.sh"
    registry_load
    resolve_modules good retry
    state_init
    module_handler_execute() { printf "%s\n" "$1" >>"$HOME/calls"; [[ "$1" != retry ]]; }
    module_execute_order install || true
    module_handler_execute() { printf "%s\n" "$1" >>"$HOME/calls"; return 0; }
    module_execute_order install
  '
  [ "$status" -eq 0 ]
  [ "$(grep -c '^good$' "$TEST_HOME/calls")" -eq 1 ]
  [ "$(grep -c '^retry$' "$TEST_HOME/calls")" -eq 2 ]
  grep -Fxq retry "$TEST_HOME/state/developer-bootstrap/completed"
}
