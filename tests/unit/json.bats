#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "additive JSON merge preserves existing conflicting settings" {
  command -v jq >/dev/null 2>&1 || skip "jq is required"
  printf '{"editor.fontSize": 16}\n' >"$TEST_HOME/settings.json"
  printf '{"editor.fontSize": 12, "files.insertFinalNewline": true}\n' >"$TEST_HOME/additions.json"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_NON_INTERACTIVE=1 bash -c 'source "$DB_ROOT/lib/config.sh"; state_init; merge_json_additive "$HOME/additions.json" "$HOME/settings.json"'
  [ "$status" -eq 0 ]
  [ "$(jq -r '."editor.fontSize"' "$TEST_HOME/settings.json")" -eq 16 ]
  [ "$(jq -r '."files.insertFinalNewline"' "$TEST_HOME/settings.json.developer-bootstrap.new")" = true ]
}

@test "invalid existing JSON is never overwritten" {
  command -v jq >/dev/null 2>&1 || skip "jq is required"
  printf '{broken\n' >"$TEST_HOME/settings.json"
  printf '{"safe": true}\n' >"$TEST_HOME/additions.json"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_NON_INTERACTIVE=1 bash -c 'source "$DB_ROOT/lib/config.sh"; state_init; merge_json_additive "$HOME/additions.json" "$HOME/settings.json"'
  [ "$status" -ne 0 ]
  [ "$(<"$TEST_HOME/settings.json")" = '{broken' ]
}
