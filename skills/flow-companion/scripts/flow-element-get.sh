#!/usr/bin/env bash
# Usage: flow-element-get.sh <kind> <element-id> [--flow <flow-id>] [--out <file>]
# kind: map|navigation|group (need --flow) or page|value|type|service|macro.
# Prints (or saves) one element as JSON. Read-only.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq; load_env
kind="${1:?kind}"; id="${2:?element id}"; shift 2
flow=""; out=""
while [[ $# -gt 0 ]]; do case "$1" in
  --flow) flow="$2"; shift 2;; --out) out="$2"; shift 2;; *) die "unknown arg $1";; esac; done
json="$(flow_api GET "$(element_path "$kind" "$flow" "$id")" | jq '.')"
if [[ -n "$out" ]]; then mkdir -p "$(dirname "$out")"; echo "$json" > "$out"; echo "Saved $kind $id -> $out"
else echo "$json"; fi
