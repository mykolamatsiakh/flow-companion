#!/usr/bin/env bash
# Usage: flow-run-link.sh <flow-id> [--player <name>] [--version <id>|--latest] [--environment <id>]
# Prints a URL that opens the flow in a player, e.g. to test a snapshot before activating it.
#   --latest       uses the newest snapshot (one read-only API call)
#   no version     runs the active version
source "$(dirname "$0")/flow-common.sh"
require_tools jq; load_env
flow="${1:?flow id}"; shift
player="default"; version=""; env=""
while [[ $# -gt 0 ]]; do case "$1" in
  --player) player="$2"; shift 2;; --version) version="$2"; shift 2;; --environment) env="$2"; shift 2;;
  --latest) require_tools curl
            version="$(flow_api GET "/api/draw/1/flow/snap/$flow" | jq -r 'sort_by(.dateCreated) | last | (.id.versionId // .versionId // empty)')"
            [[ -n "$version" ]] || die "flow has no snapshots yet: run flow-snapshot.sh first"; shift;;
  *) die "unknown arg $1";; esac; done
url="$FLOW_BASE_URL/$FLOW_TENANT_ID/play/$player?flow-id=$flow"
[[ -n "$version" ]] && url+="&flow-version-id=$version"
[[ -n "$env" ]] && url+="&environment-id=$env"
echo "$url"
