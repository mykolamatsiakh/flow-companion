#!/usr/bin/env bash
# Usage: flow-values.sh [name-filter]
# Lists values in the tenant: id, name, content type (and type id for objects/lists). Read-only.
# Also how to find system values such as $True (needed for decision rules like IS_EMPTY).
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq; load_env
f="${1:-}"
flow_api GET /api/draw/1/element/value | jq -r --arg f "$f" '
  map(select(($f == "") or ((.developerName // "") | ascii_downcase | contains($f | ascii_downcase))))
  | sort_by(.developerName) | .[]
  | [.id, .developerName, .contentType, (.typeElementId // "")] | @tsv'
