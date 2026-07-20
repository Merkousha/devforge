#!/usr/bin/env bash
set -Eeuo pipefail

DB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="${1:-$DB_ROOT/developer-bootstrap.spdx.json}"
namespace="https://github.com/${GITHUB_REPOSITORY:-local/developer-bootstrap}/spdx/${GITHUB_SHA:-unreleased}"
created="$(date -u +'%Y-%m-%dT%H:%M:%SZ')"
declare -a files=()
declare -a file_hashes=()
declare -a file_ids=()

json_escape() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  value="${value//$'\n'/\\n}"
  value="${value//$'\r'/\\r}"
  value="${value//$'\t'/\\t}"
  printf '%s' "$value"
}

while IFS= read -r -d '' file; do files+=("$file"); done < <(find "$DB_ROOT" -path "$DB_ROOT/.git" -prune -o -type f ! -name 'bootstrap-report.md' ! -name '*.spdx.json' -print0 | sort -z)
for index in "${!files[@]}"; do
  relative="${files[$index]#"$DB_ROOT/"}"
  file_hashes[index]="$(sha256sum "${files[$index]}" | awk '{print $1}')"
  file_ids[index]="$(printf '%s-%s' "$relative" "${file_hashes[index]:0:12}" | tr -c 'A-Za-z0-9.-' '-')"
done
{
  printf '{\n'
  printf '  "spdxVersion": "SPDX-2.3",\n'
  printf '  "dataLicense": "CC0-1.0",\n'
  printf '  "SPDXID": "SPDXRef-DOCUMENT",\n'
  printf '  "name": "developer-bootstrap",\n'
  printf '  "documentNamespace": "%s",\n' "$(json_escape "$namespace")"
  printf '  "creationInfo": {"created": "%s", "creators": ["Tool: developer-bootstrap-generate-sbom"]},\n' "$created"
  printf '  "documentDescribes": ["SPDXRef-Package-developer-bootstrap"],\n'
  printf '  "packages": [{"name": "developer-bootstrap", "SPDXID": "SPDXRef-Package-developer-bootstrap", "downloadLocation": "NOASSERTION", "filesAnalyzed": true, "licenseConcluded": "MIT", "licenseDeclared": "MIT", "copyrightText": "NOASSERTION"}],\n'
  printf '  "files": [\n'
  for index in "${!files[@]}"; do
    relative="${files[$index]#"$DB_ROOT/"}"
    ((index == 0)) || printf ',\n'
    printf '    {"fileName": "./%s", "SPDXID": "SPDXRef-File-%s", "checksums": [{"algorithm": "SHA256", "checksumValue": "%s"}], "licenseConcluded": "NOASSERTION", "licenseInfoInFiles": ["NOASSERTION"], "copyrightText": "NOASSERTION"}' "$(json_escape "$relative")" "${file_ids[$index]}" "${file_hashes[$index]}"
  done
  printf '\n  ],\n'
  printf '  "relationships": [\n'
  for index in "${!files[@]}"; do
    ((index == 0)) || printf ',\n'
    printf '    {"spdxElementId": "SPDXRef-Package-developer-bootstrap", "relationshipType": "CONTAINS", "relatedSpdxElement": "SPDXRef-File-%s"}' "${file_ids[$index]}"
  done
  printf '\n  ]\n}\n'
} >"$output"
printf 'Wrote SPDX SBOM: %s\n' "$output"
