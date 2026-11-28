#!/usr/bin/env bash
# Usage: flow-create.sh "<flow name>" ["<summary>"] [--yes]
# Creates a new, empty flow (a draft with a start element). Refuses if the name exists.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq; load_env
yes=0; pos=()
for arg in "$@"; do [[ "$arg" == "--yes" ]] && yes=1 || pos+=("$arg"); done
name="${pos[0]:?usage: flow-create.sh \"<flow name>\" [\"<summary>\"] [--yes]}"; summary="${pos[1]:-}"

if flow_api GET /api/draw/1/flow | jq -e --arg n "$name" 'any(.[]; .developerName == $n)' >/dev/null; then
  die "a flow named '$name' already exists. Pick another name or pull and edit that flow."
fi
if (( ! yes )); then read -r -p "Create new flow '$name'? [y/N] " ans; [[ "$ans" == [yY] ]] || { echo "Cancelled."; exit 1; }; fi
body="$(mktemp)"
# authorization is required. PUBLIC = anyone with the run link can open the flow (Flow's default for
# new flows). For real data, restrict it in Flow (identity service) before sharing any run link.
jq -n --arg n "$name" --arg s "$summary" '{developerName:$n, developerSummary:$s, allowJumping:false, enableHistoricalNavigation:false,
  authorization:{globalAuthenticationType:"PUBLIC", streamBehaviourType:"NONE", serviceElementId:null, groups:[], users:[], locations:[]}}' > "$body"
resp="$(flow_api POST /api/draw/1/flow "$body")"; rm -f "$body"
fid="$(echo "$resp" | jq -r '.id.id // .id')"
echo "Created flow '$name' with id $fid"
echo "Note: run access is PUBLIC (anyone with the run link). Restrict it in Flow before using real data."
echo "Next: flow-pull.sh $fid, then build pages/values with flow-build.py and map elements with --flow $fid"
