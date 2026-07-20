#!/usr/bin/env bash
set -Eeuo pipefail

printf 'sample plugin: module=%s operation=%s dry-run=%s\n' \
  "${DB_PLUGIN_MODULE_ID:?}" "${DB_PLUGIN_OPERATION:?}" "${DB_DRY_RUN:-0}"
