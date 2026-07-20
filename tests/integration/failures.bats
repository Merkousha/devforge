#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "unsupported Ubuntu version is rejected" {
  printf 'ID=ubuntu\nVERSION_ID=22.04\nVERSION_CODENAME=jammy\n' >"$TEST_HOME/os-release"
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_OS_RELEASE_FILE="$TEST_HOME/os-release" "$PROJECT_ROOT/install.sh" --dry-run --non-interactive --only preflight
  [ "$status" -ne 0 ]
  [[ "$output" == *'Supported hosts are Ubuntu 24.04/26.04 amd64'* ]]
}

@test "missing internet fails preflight and is recorded" {
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_TEST_NO_INTERNET=1 "$PROJECT_ROOT/install.sh" --non-interactive --only preflight
  [ "$status" -ne 0 ]
  grep -Fxq preflight "$TEST_HOME/state/developer-bootstrap/failed"
}

@test "failed package installation propagates failure" {
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env PATH="$PROJECT_ROOT/tests/fixtures/bin:$PATH" HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" bash -c 'source "$DB_ROOT/lib/apt.sh"; state_init; apt_install developer-bootstrap-test-package'
  [ "$status" -eq 42 ]
}
