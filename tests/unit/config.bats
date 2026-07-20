#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "unattended config preserves an existing file" {
  printf 'user content\n' >"$TEST_HOME/target"
  printf 'generated content\n' >"$TEST_HOME/source"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_NON_INTERACTIVE=1 bash -c 'source "$DB_ROOT/lib/config.sh"; state_init; install_config "$HOME/source" "$HOME/target"'
  [ "$status" -eq 0 ]
  [ "$(<"$TEST_HOME/target")" = 'user content' ]
  [ "$(<"$TEST_HOME/target.developer-bootstrap.new")" = 'generated content' ]
}

@test "install_config is idempotent for equal content" {
  printf 'same\n' >"$TEST_HOME/target"
  cp "$TEST_HOME/target" "$TEST_HOME/source"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_NON_INTERACTIVE=1 bash -c 'source "$DB_ROOT/lib/config.sh"; state_init; install_config "$HOME/source" "$HOME/target"'
  [ "$status" -eq 0 ]
  [ ! -e "$TEST_HOME/target.developer-bootstrap.new" ]
}
