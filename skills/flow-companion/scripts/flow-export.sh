#!/usr/bin/env bash
# Usage: flow-export.sh <flow-id> [<version-id>]
# Saves a full flow package (every element the flow uses) to active-development/packages/.
# Read-only. Take one before larger changes: it is your restore point.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq; load_env
flow="${1:?flow id}"; version="${2:-}"
path="/api/package/1/flow/$flow"; [[ -n "$version" ]] && path+="/$version"
pkg="$(flow_api GET "$path")"
name="$(echo "$pkg" | jq -r '.flowDeveloperName // .developerName // "flow"')"
mkdir -p "$WORK_DIR/packages"
out="$WORK_DIR/packages/$(slug "$name")-${version:-latest}-$(date -u +%Y%m%dT%H%M%SZ).json"
echo "$pkg" | jq '.' > "$out"
echo "Exported package for '$name' -> $out ($(wc -c < "$out") bytes)"
