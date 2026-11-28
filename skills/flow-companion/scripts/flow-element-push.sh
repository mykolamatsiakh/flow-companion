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

# Read back and compare the content fields we sent.
back="$(flow_api GET "$(element_path "$kind" "$flow" "$new_id")")"
if diff -q <(jq -S 'del(.id, .dateCreated, .dateModified, .whoCreated, .whoModified, .whoOwner)' "$file") \
           <(echo "$back" | jq -S 'del(.id, .dateCreated, .dateModified, .whoCreated, .whoModified, .whoOwner)') >/dev/null; then
  echo "OK: $kind $new_id pushed and read back identical."
else
  echo "WARNING: $kind $new_id pushed, but the read-back differs from what was sent."
  echo "Flow may have normalised some fields. Review:"
  diff -u <(jq -S '.' "$file") <(echo "$back" | jq -S '.') | sed -n '3,80p' || true
fi
if [[ -z "$id" ]]; then
  # Created: write the server id back into the local file so later links can reference it.
  tmp="$(mktemp)"; jq --arg id "$new_id" '.id = $id' "$file" > "$tmp" && mv "$tmp" "$file"
  echo "Created $kind '$(jq -r '.developerName' "$file")' with id $new_id (saved into $file)"
fi
echo "Draft changed. Run flow-snapshot.sh to version it; nothing is live yet."
