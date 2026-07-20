#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "legacy state migrates once and preserves old records" {
  state_dir="$TEST_HOME/state/developer-bootstrap"
  mkdir -p "$state_dir"
  printf 'docker\nsecurity-tools\n' >"$state_dir/completed"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" bash -c 'source "$DB_ROOT/lib/state.sh"; state_init; state_init; printf "%s\n" "$(cat "$DB_STATE_DIR/schema-version")"; grep -Fx containers/docker "$DB_STATE_DIR/completed"; grep -Fx security/toolkit "$DB_STATE_DIR/completed"; grep -c "migrated.*schema" "$DB_STATE_DIR/events.tsv"'
  [ "$status" -eq 0 ]
  [ "${lines[0]}" -eq 2 ]
  [ "${lines[-1]}" -eq 1 ]
  [ "$(stat -c '%a' "$state_dir/schema-version")" -eq 600 ]
}
