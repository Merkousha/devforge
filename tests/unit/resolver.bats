#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

resolve_fixture() {
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  env DB_ROOT="$PROJECT_ROOT" DB_MODULES_DIR="$TEST_HOME/modules" DB_DISABLE_PLUGINS=1 bash -c 'source "$DB_ROOT/lib/resolver.sh"; registry_load; resolve_modules "$@"; printf "%s\n" "${DB_RESOLVE_ORDER[@]}"' _ "$@"
}

@test "linear dependencies resolve in deterministic order" {
  write_test_module "$TEST_HOME/modules" base
  write_test_module "$TEST_HOME/modules" middle base
  write_test_module "$TEST_HOME/modules" top middle
  run resolve_fixture top
  [ "$status" -eq 0 ]
  [ "$output" = $'base\nmiddle\ntop' ]
}

@test "shared dependencies are emitted once" {
  write_test_module "$TEST_HOME/modules" shared
  write_test_module "$TEST_HOME/modules" left shared
  write_test_module "$TEST_HOME/modules" right shared
  run resolve_fixture left right
  [ "$status" -eq 0 ]
  [ "$(printf '%s\n' "$output" | grep -c '^shared$')" -eq 1 ]
}

@test "cycles are rejected clearly" {
  write_test_module "$TEST_HOME/modules" first second
  write_test_module "$TEST_HOME/modules" second first
  run resolve_fixture first
  [ "$status" -ne 0 ]
  [[ "$output" == *"Dependency cycle detected"* ]]
}

@test "conflicts and duplicate applications are rejected" {
  write_test_module "$TEST_HOME/modules" one "" two
  write_test_module "$TEST_HOME/modules" two
  run resolve_fixture one two
  [ "$status" -ne 0 ]
  [[ "$output" == *"Module conflict"* ]]

  rm -rf "$TEST_HOME/modules"
  write_test_module "$TEST_HOME/modules" apt-app "" "" editor
  write_test_module "$TEST_HOME/modules" snap-app "" "" editor
  run resolve_fixture apt-app snap-app
  [ "$status" -ne 0 ]
  [[ "$output" == *"Duplicate application source"* ]]
}

@test "missing dependencies are rejected" {
  write_test_module "$TEST_HOME/modules" top missing
  run resolve_fixture top
  [ "$status" -ne 0 ]
  [[ "$output" == *"unresolved dependency"* ]]
}
