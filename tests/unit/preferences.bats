#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

@test "disabled package channels are rejected" {
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env DB_ROOT="$PROJECT_ROOT" bash -c 'source "$DB_ROOT/lib/module-cli.sh"; DB_RESOLVE_ORDER=(fake); DB_META["fake|source_type"]=snap; DB_PREFER_SOURCE=apt; DB_DISABLE_SNAP=1; DB_DISABLE_FLATPAK=0; validate_source_preferences'
  [ "$status" -ne 0 ]
  [[ "$output" == *"requires Snap"* ]]
}

@test "explicit source preference accepts apt flatpak and snap" {
  for preference in apt flatpak snap; do
    # Expanded by the child shell after env assignment.
    # shellcheck disable=SC2016
    run env DB_ROOT="$PROJECT_ROOT" PREFERENCE="$preference" bash -c 'source "$DB_ROOT/lib/module-cli.sh"; DB_RESOLVE_ORDER=(); DB_PREFER_SOURCE="$PREFERENCE"; DB_DISABLE_SNAP=0; DB_DISABLE_FLATPAK=0; validate_source_preferences'
    [ "$status" -eq 0 ]
  done
}
