#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "core registry parses without evaluating metadata" {
  marker="$TEST_HOME/evaluated"
  write_test_module "$TEST_HOME/modules" safe
  # Deliberately literal to prove metadata is never evaluated.
  # shellcheck disable=SC2016
  printf 'license_notes=$(touch %s)\n' "$marker" >>"$TEST_HOME/modules/safe/module.conf"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env DB_ROOT="$PROJECT_ROOT" DB_MODULES_DIR="$TEST_HOME/modules" DB_DISABLE_PLUGINS=1 MARKER="$marker" bash -c 'source "$DB_ROOT/lib/registry.sh"; registry_load; registry_resolve safe'
  [ "$status" -eq 0 ]
  [ "$output" = safe ]
  [ ! -e "$marker" ]
}

@test "invalid and unknown metadata fields are rejected" {
  write_test_module "$TEST_HOME/modules" broken
  printf 'unexpected_field=value\n' >>"$TEST_HOME/modules/broken/module.conf"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env DB_ROOT="$PROJECT_ROOT" DB_MODULES_DIR="$TEST_HOME/modules" DB_DISABLE_PLUGINS=1 bash -c 'source "$DB_ROOT/lib/registry.sh"; registry_load'
  [ "$status" -ne 0 ]
  [[ "$output" == *"unknown metadata field"* ]]
}

@test "built-in registry exposes hierarchical aliases" {
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env DB_ROOT="$PROJECT_ROOT" DB_DISABLE_PLUGINS=1 bash -c 'source "$DB_ROOT/lib/registry.sh"; registry_load; registry_resolve docker; printf "\n"; registry_resolve python; printf "\n"; registry_resolve codex; printf "\n"'
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = containers/docker ]
  [ "${lines[1]}" = languages/python ]
  [ "${lines[2]}" = ai/codex ]
}
