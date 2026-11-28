#!/usr/bin/env bash
# Usage: flow-run-link.sh <flow-id> [--player <name>] [--version <id>|--latest] [--environment <id>] [--legacy-player]
# Prints a URL that opens the flow in a player, e.g. to test a snapshot before activating it.
#   --latest          newest snapshot (one read-only API call); no version = the active version
#   --environment     defaults to FLOW_ENVIRONMENT_ID in .env. Tenants with environments need it.
#   host              FLOW_PLAYER_HOST in .env (e.g. https://us.flow-prod.boomi.com), else FLOW_BASE_URL.
#                     Use the host your tenant shows in the Flow UI: the generic host may not run it.
#   path              /<tenant>/play/theme/<player> (current players are themes);
#                     --legacy-player uses the old /<tenant>/play/<player>.
source "$(dirname "$0")/flow-common.sh"
require_tools jq; load_env
flow="${1:?flow id}"; shift
player="default"; version=""; env="${FLOW_ENVIRONMENT_ID:-}"; legacy=0
while [[ $# -gt 0 ]]; do case "$1" in
  --player) player="$2"; shift 2;; --version) version="$2"; shift 2;; --environment) env="$2"; shift 2;;
  --legacy-player) legacy=1; shift;;
  --latest) require_tools curl
            version="$(flow_api GET "/api/draw/1/flow/snap/$flow" | jq -r 'sort_by(.dateCreated) | last | (.id.versionId // .versionId // empty)')"
            [[ -n "$version" ]] || die "flow has no snapshots yet: run flow-snapshot.sh first"; shift;;
  *) die "unknown arg $1";; esac; done
host="${FLOW_PLAYER_HOST:-$FLOW_BASE_URL}"; host="${host%/}"
p="$(jq -rn --arg n "$player" '$n|@uri')"
if (( legacy )); then url="$host/$FLOW_TENANT_ID/play/$p?flow-id=$flow"; else url="$host/$FLOW_TENANT_ID/play/theme/$p?flow-id=$flow"; fi
[[ -n "$version" ]] && url+="&flow-version-id=$version"
[[ -n "$env" ]] && url+="&environment-id=$env"
echo "$url"
[[ -z "$env" ]] && echo "Note: no environment id. If the link shows 'Something went wrong', set FLOW_ENVIRONMENT_ID." >&2
[[ -z "${FLOW_PLAYER_HOST:-}" ]] && echo "Note: using $host. If your tenant lives on a regional host, set FLOW_PLAYER_HOST." >&2
exit 0
