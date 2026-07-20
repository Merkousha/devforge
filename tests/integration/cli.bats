#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "help succeeds" {
  run "$PROJECT_ROOT/install.sh" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *'--profile NAME'* ]]
}

@test "unknown arguments fail clearly" {
  run "$PROJECT_ROOT/install.sh" --unknown
  [ "$status" -ne 0 ]
  [[ "$output" == *'Unknown option'* ]]
}

@test "profile selection chooses minimal modules" {
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/install.sh" --dry-run --non-interactive --profile minimal
  [ "$status" -eq 0 ]
  [[ "$output" == *'Starting module: core'* ]]
  [[ "$output" != *'Starting module: docker'* ]]
}

@test "full dry-run does not create user state" {
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/install.sh" --dry-run --non-interactive --profile full
  [ "$status" -eq 0 ]
  [ ! -e "$TEST_HOME/state/developer-bootstrap" ]
  [ ! -e "$TEST_HOME/.zshrc" ]
}

@test "resume skips a recorded module" {
  mkdir -p "$TEST_HOME/state/developer-bootstrap"
  printf 'core\n' >"$TEST_HOME/state/developer-bootstrap/completed"
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/install.sh" --dry-run --resume --only core
  [ "$status" -eq 0 ]
  [[ "$output" == *'already completed: core'* ]]
}
