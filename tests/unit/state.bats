#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "state records unique completion entries" {
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" bash -c 'source "$DB_ROOT/lib/state.sh"; state_init; state_mark completed core; state_mark completed core; wc -l <"$DB_STATE_DIR/completed"'
  [ "$status" -eq 0 ]
  [ "${lines[-1]}" -eq 1 ]
}

@test "dry-run creates no state directory" {
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_DRY_RUN=1 bash -c 'source "$DB_ROOT/lib/state.sh"; state_init; state_mark completed core'
  [ "$status" -eq 0 ]
  [ ! -e "$TEST_HOME/state/developer-bootstrap" ]
}
