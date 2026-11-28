#!/usr/bin/env bash
# Usage: flow-versions.sh <flow-id> [--diff <versionBefore> <versionAfter>]
# Lists snapshots of a flow (newest first), or diffs two versions. Read-only.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq; load_env
flow="${1:?flow id}"; shift
if [[ "${1:-}" == "--diff" ]]; then
  flow_api GET "/api/draw/1/flow/snap/$flow/diff/${2:?before}/${3:?after}" | jq '.'
  exit 0
fi
flow_api GET "/api/draw/1/flow/snap/$flow" | jq -r '
  sort_by(.dateCreated) | reverse | .[]
  | [(.id.versionId // .versionId), (.dateCreated // ""), (.comment // "")] | @tsv'
