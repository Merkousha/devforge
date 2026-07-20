#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "module CLI supports list category search info and sources" {
  run "$PROJECT_ROOT/bin/developer-bootstrap" list --category ai
  [ "$status" -eq 0 ]
  [[ "$output" == *"ai/codex"* ]]
  [[ "$output" != *"containers/docker"* ]]

  run "$PROJECT_ROOT/bin/developer-bootstrap" search reconnaissance
  [ "$status" -eq 0 ]
  [[ "$output" == *"security/recon"* ]]

  run "$PROJECT_ROOT/bin/developer-bootstrap" info docker
  [ "$status" -eq 0 ]
  [[ "$output" == *"containers/docker"* ]]

  run "$PROJECT_ROOT/bin/developer-bootstrap" sources codex
  [ "$status" -eq 0 ]
  [[ "$output" == *"TLS-only official installer"* ]]
}

@test "module install dry-run shows one complete plan and mutates nothing" {
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/bin/developer-bootstrap" install docker python node --dry-run --non-interactive
  [ "$status" -eq 0 ]
  [[ "$output" == *"Resolved order:"* ]]
  [[ "$output" == *"containers/docker"* ]]
  [[ "$output" == *"languages/mise"* ]]
  [[ "$output" == *"Estimated download:"* ]]
  [ ! -e "$TEST_HOME/state/developer-bootstrap" ]
}

@test "module install without selection defaults to the developer profile" {
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/bin/developer-bootstrap" install --dry-run --non-interactive
  [ "$status" -eq 0 ]
  [[ "$output" == *"system/preflight"* ]]
  [[ "$output" == *"languages/python"* ]]
  [[ "$output" == *"diagnostics/report"* ]]
  [[ "$output" != *"security/toolkit"* ]]
  [ ! -e "$TEST_HOME/state/developer-bootstrap" ]
}

@test "focused profile expands only registry module IDs" {
  run "$PROJECT_ROOT/bin/developer-bootstrap" plan --profile security-web --non-interactive
  [ "$status" -eq 0 ]
  [[ "$output" == *"security/web/ffuf"* ]]
  [[ "$output" == *"security/web/feroxbuster"* ]]
  [[ "$output" != *"ai/codex"* ]]
}

@test "module verify and update commands validate their arguments" {
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/bin/developer-bootstrap" verify diagnostics/report --non-interactive
  [ "$status" -eq 0 ]
  [ ! -e "$TEST_HOME/state/developer-bootstrap" ]
  run "$PROJECT_ROOT/bin/developer-bootstrap" update unknown-module --dry-run --non-interactive
  [ "$status" -ne 0 ]
  [[ "$output" == *"Unknown module"* ]]
}

@test "module remove and update dry-runs use canonical lifecycle plans" {
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/bin/developer-bootstrap" remove docker --dry-run --non-interactive
  [ "$status" -eq 0 ]
  [[ "$output" == *"Operation:          remove"* ]]
  [[ "$output" == *"containers/docker"* ]]

  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/bin/developer-bootstrap" update codex --dry-run --non-interactive
  [ "$status" -eq 0 ]
  [[ "$output" == *"Operation:          update"* ]]
  [ ! -e "$TEST_HOME/state/developer-bootstrap" ]
}

@test "module removal refuses an installed dependent left behind" {
  mkdir -p "$TEST_HOME/state/developer-bootstrap"
  printf 'languages/python\n' >"$TEST_HOME/state/developer-bootstrap/completed"
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/bin/developer-bootstrap" remove languages/mise --dry-run --non-interactive
  [ "$status" -ne 0 ]
  [[ "$output" == *"languages/python depends on it"* ]]
}

@test "module-level uninstall removes only a tracked safe user artifact" {
  mkdir -p "$TEST_HOME/.local/bin" "$TEST_HOME/state/developer-bootstrap"
  printf '#!/bin/sh\n' >"$TEST_HOME/.local/bin/codex"
  printf 'file\tai/codex\t%s\n' "$TEST_HOME/.local/bin/codex" >"$TEST_HOME/state/developer-bootstrap/installed.tsv"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_NON_INTERACTIVE=1 bash -c 'source "$DB_ROOT/lib/handlers.sh"; registry_load; state_init; module_remove_tracked ai/codex'
  [ "$status" -eq 0 ]
  [ ! -e "$TEST_HOME/.local/bin/codex" ]
  grep -Fxq ai/codex "$TEST_HOME/state/developer-bootstrap/removed"
}
