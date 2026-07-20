#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tag="${1:-${GITHUB_REF_NAME:-}}"
[[ "$tag" =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)$ ]] || {
  printf 'Expected a Semantic Versioning tag such as v1.2.3\n' >&2
  exit 1
}
version="${tag#v}"
grep -Fxq "## [$version] - $(date -u +%Y-%m-%d)" "$DB_ROOT/CHANGELOG.md" || {
  printf 'CHANGELOG.md needs a release heading: ## [%s] - %s\n' "$version" "$(date -u +%Y-%m-%d)" >&2
  exit 1
}
