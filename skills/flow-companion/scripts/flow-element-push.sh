#!/usr/bin/env bash
# Usage: flow-element-push.sh <kind> <file.json> [--flow <flow-id>] [--yes]
# Writes one element back to the tenant, safely:
#   1. fetches the current server copy and saves it to active-development/.backups/
#   2. shows a diff of what will change and asks for confirmation (skip with --yes)
#   3. POSTs the element, then reads it back and checks the fields you changed stuck.
# Changes the editable (draft) version only; nothing goes live until a snapshot
# is activated or released.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq diff; load_env
kind="${1:?kind}"; file="${2:?json file}"; shift 2
flow=""; yes=0
while [[ $# -gt 0 ]]; do case "$1" in
  --flow) flow="$2"; shift 2;; --yes) yes=1; shift;; *) die "unknown arg $1";; esac; done
[[ -f "$file" ]] || die "no such file: $file"
jq empty "$file" 2>/dev/null || die "$file is not valid JSON"
id="$(jq -r '.id // empty' "$file")"

norm() { jq -S 'del(.dateCreated, .dateModified, .whoCreated, .whoModified, .whoOwner)' ; }

if [[ -n "$id" ]]; then
  bdir="$WORK_DIR/.backups/$(date -u +%Y%m%dT%H%M%SZ)"; mkdir -p "$bdir"
  flow_api GET "$(element_path "$kind" "$flow" "$id")" | jq '.' > "$bdir/$kind-$id.json"
  echo "Backup of current server copy: $bdir/$kind-$id.json"
  if diff -q <(norm < "$bdir/$kind-$id.json") <(norm < "$file") >/dev/null; then
    echo "No changes against the server copy. Nothing to push."; exit 0; fi
  echo "--- changes (server -> local) ---"
  diff -u <(norm < "$bdir/$kind-$id.json") <(norm < "$file") | sed -n '3,200p' || true
else
  echo "No .id in $file: this will CREATE a new $kind element."
fi

if (( ! yes )); then
  read -r -p "Push this $kind element? [y/N] " ans; [[ "$ans" == y || "$ans" == Y ]] || { echo "Cancelled."; exit 1; }
fi

resp="$(flow_api POST "$(element_path "$kind" "$flow")" "$file")"
new_id="$(echo "$resp" | jq -r '.id // empty')"; [[ -n "$new_id" ]] || die "push returned no id"

# Read back and compare only what we sent. Flow adds audit fields (dates, who*), fills nulls,
# and assigns its own ids to nested parts (containers, components, outcomes): ignore those.
back="$(flow_api GET "$(element_path "$kind" "$flow" "$new_id")")"
NORM='def strip: walk(if type == "object" then
          with_entries(select(.key | test("^(id|pageContainerId|dateCreated|dateModified|whoCreated|whoModified|whoOwner|elementType|updateByName)$") | not))
          | with_entries(select(.value != null and .value != [] and .value != ""))
        else . end);'
sent="$(jq -S "$NORM strip" "$file")"
got="$(echo "$back" | jq -S --argjson keys "$(jq 'keys' "$file")" "$NORM with_entries(select(.key as \$k | \$keys | index(\$k))) | strip")"
if [[ "$sent" == "$got" ]]; then
  echo "OK: $kind $new_id pushed and read back matches what was sent."
else
  echo "WARNING: $kind $new_id pushed, but Flow stored something different from what was sent:"
  diff -u <(echo "$sent") <(echo "$got") | sed -n '3,60p' || true
  echo "Check those fields: Flow may have dropped a field it doesn't accept."
fi
if [[ -z "$id" ]]; then
  # Created: write the server id back into the local file so later links can reference it.
  tmp="$(mktemp)"; jq --arg id "$new_id" '.id = $id' "$file" > "$tmp" && mv "$tmp" "$file"
  echo "Created $kind '$(jq -r '.developerName' "$file")' with id $new_id (saved into $file)"
fi
echo "Draft changed. Run flow-snapshot.sh to version it; nothing is live yet."
