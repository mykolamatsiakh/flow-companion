#!/usr/bin/env bash
# Usage: flow-snapshot.sh <flow-id> "<comment>"
# Creates a snapshot (immutable version) of the flow's current draft.
# Does NOT activate or release it. Prints the new version id.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq; load_env
flow="${1:?flow id}"; comment="${2:?comment}"
body="$(mktemp)"; jq -n --arg c "$comment" '$c' > "$body"
resp="$(flow_api POST "/api/draw/1/flow/snap/$flow" "$body")"; rm -f "$body"
ver="$(echo "$resp" | jq -r '.id.versionId // .versionId // empty')"
echo "Snapshot created: flow $flow version ${ver:-<see response>}"
echo "Not activated. Test it in your player before activating or releasing."
