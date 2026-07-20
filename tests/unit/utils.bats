#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

@test "csv_contains matches complete values only" {
  run bash -c 'source "$1/lib/utils.sh"; csv_contains "docker,node" docker' _ "$PROJECT_ROOT"
  [ "$status" -eq 0 ]
  run bash -c 'source "$1/lib/utils.sh"; csv_contains "docker,node" dock' _ "$PROJECT_ROOT"
  [ "$status" -ne 0 ]
}

@test "shell_join quotes unsafe arguments" {
  run bash -c 'source "$1/lib/utils.sh"; shell_join echo "hello world"' _ "$PROJECT_ROOT"
  [ "$status" -eq 0 ]
  [ "$output" = 'echo hello\ world' ]
}

@test "redaction hides URL credentials and tokens" {
  run bash -c 'source "$1/lib/verify.sh"; printf "%s\n" "https://alice:pass@example.test/?token=secret" "Authorization: Bearer abc123" "Bearer standalonecredential" "{\"api_key\": \"xyz\"}" "tool --token flag-secret" | redact' _ "$PROJECT_ROOT"
  [ "$status" -eq 0 ]
  [[ "$output" != *pass* ]]
  [[ "$output" != *secret* ]]
  [[ "$output" != *abc123* ]]
  [[ "$output" != *standalonecredential* ]]
  [[ "$output" != *xyz* ]]
  [[ "$output" == *REDACTED* ]]
}
