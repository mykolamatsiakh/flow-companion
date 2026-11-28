#!/usr/bin/env bash
# Usage: flow-pull.sh <flow-id>
# Pulls the editable version of a flow into active-development/flows/<name>/:
#   flow.json, map/<id>.json (one per map element), navigation/<id>.json,
#   page/<id>.json for every page a map element uses. Read-only on the tenant.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq; load_env
flow="${1:?usage: flow-pull.sh <flow-id>}"

flow_json="$(flow_api GET "/api/draw/1/flow/$flow")"
name="$(echo "$flow_json" | jq -r '.developerName // "flow"')"
dir="$WORK_DIR/flows/$(slug "$name")"
mkdir -p "$dir/map" "$dir/navigation" "$dir/page"
# The editing token is session state, not content: keep it out of the saved copy.
echo "$flow_json" | jq 'del(.editingToken)' > "$dir/flow.json"
tok="$(echo "$flow_json" | jq -r '.editingToken // empty')"
[[ -n "$tok" ]] || die "flow response has no editingToken"

maps="$(flow_api GET "/api/draw/1/flow/$flow/$tok/element/map")"
echo "$maps" | jq -c '.[]' | while read -r el; do
  id="$(echo "$el" | jq -r '.id')"; echo "$el" | jq '.' > "$dir/map/$id.json"
done

navs="$(flow_api GET "/api/draw/1/flow/$flow/$tok/element/navigation" || echo '[]')"
echo "$navs" | jq -c '.[]?' | while read -r el; do
  id="$(echo "$el" | jq -r '.id')"; echo "$el" | jq '.' > "$dir/navigation/$id.json"
done

for pid in $(echo "$maps" | jq -r '.[].pageElementId // empty' | sort -u); do
  flow_api GET "/api/draw/1/element/page/$pid" | jq '.' > "$dir/page/$pid.json"
done

jq -n --arg flow "$flow" --arg name "$name" --arg at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --argjson maps "$(ls "$dir/map" | wc -l)" --argjson pages "$(ls "$dir/page" | wc -l)" \
  '{flowId:$flow, name:$name, pulledAt:$at, mapElements:$maps, pages:$pages}' > "$dir/pull.json"
echo "Pulled '$name' -> $dir ($(ls "$dir/map" | wc -l) map elements, $(ls "$dir/page" | wc -l) pages)"
echo "Next: python3 $(dirname "$0")/flow-explain.py $dir"
