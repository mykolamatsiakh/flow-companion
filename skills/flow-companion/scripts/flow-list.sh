#!/usr/bin/env bash
# Usage: flow-list.sh [name-filter]
# Lists flows in the tenant: id, name, last modified. Read-only.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq; load_env
filter="${1:-}"
flow_api GET /api/draw/1/flow | jq -r --arg f "$filter" '
  map(select(($f == "") or ((.developerName // "") | ascii_downcase | contains($f | ascii_downcase))))
  | sort_by(.developerName)
  | .[] | [.id.id // .id, .developerName, (.dateModified // "")] | @tsv'
