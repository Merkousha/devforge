#!/usr/bin/env bash
set -Eeuo pipefail

if [[ -n "${BATS_TEST_DIRNAME:-}" ]]; then
  PROJECT_ROOT="$(cd "${BATS_TEST_DIRNAME}/../.." && pwd)"
else
  PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi
export PROJECT_ROOT

make_test_home() {
  TEST_HOME="$(mktemp -d)"
  export TEST_HOME
}

remove_test_home() {
  [[ -n "${TEST_HOME:-}" && "$TEST_HOME" == /tmp/* ]] && rm -rf -- "$TEST_HOME"
}

write_test_module() {
  local root="$1" id="$2" dependencies="${3:-}" conflicts="${4:-}" application="${5:-}"
  local directory="$root/$id"
  mkdir -p "$directory"
  {
    printf 'id=%s\n' "$id"
    printf 'name=Test %s\n' "$id"
    printf 'category=test\n'
    printf 'description=Test module %s\n' "$id"
    [[ -z "$dependencies" ]] || printf 'dependencies=%s\n' "$dependencies"
    [[ -z "$conflicts" ]] || printf 'conflicts=%s\n' "$conflicts"
    [[ -z "$application" ]] || printf 'application=%s\n' "$application"
    printf 'install_handler=builtin:noop\n'
    printf 'verify_handler=builtin:verify\n'
    printf 'update_handler=builtin:noop\n'
    printf 'uninstall_handler=builtin:remove\n'
    printf 'source_type=local\n'
    printf 'source=test fixture\n'
  } >"$directory/module.conf"
}
