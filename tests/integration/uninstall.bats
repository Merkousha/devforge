#!/usr/bin/env bats
set -Eeuo pipefail
load ../test-helper

setup() { make_test_home; }
teardown() { remove_test_home; }

@test "uninstall dry-run targets only recorded module changes" {
  state_dir="$TEST_HOME/state/developer-bootstrap"
  mkdir -p "$state_dir" "$TEST_HOME/.config"
  printf 'apt\tdocker\tdocker-ce\napt\tcore\tgit\n' >"$state_dir/installed.tsv"
  printf 'docker\tdocker\t/etc/apt/sources.list.d/docker.sources\t/etc/apt/keyrings/docker.gpg\tcreated\tcreated\n' >"$state_dir/repositories.tsv"
  : >"$state_dir/configs.tsv"
  : >"$state_dir/backups.tsv"
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" "$PROJECT_ROOT/uninstall.sh" --dry-run --module docker
  [ "$status" -eq 0 ]
  [[ "$output" == *'apt-get remove -y -- docker-ce'* ]]
  [[ "$output" != *'apt-get remove -y -- git'* ]]
  [[ "$output" == *'/etc/apt/sources.list.d/docker.sources'* ]]
}

@test "backup_file records a recoverable copy" {
  printf 'original\n' >"$TEST_HOME/config"
  # Expanded by the child shell after env assignment.
  # shellcheck disable=SC2016
  run env HOME="$TEST_HOME" XDG_STATE_HOME="$TEST_HOME/state" DB_ROOT="$PROJECT_ROOT" DB_CURRENT_MODULE=shell bash -c 'source "$DB_ROOT/lib/config.sh"; state_init; backup_file "$HOME/config"'
  [ "$status" -eq 0 ]
  backup_path="$(cut -f3 "$TEST_HOME/state/developer-bootstrap/backups.tsv")"
  [ -f "$backup_path" ]
  [ "$(<"$backup_path")" = original ]
}
