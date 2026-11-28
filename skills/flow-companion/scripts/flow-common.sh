#!/usr/bin/env bash
# Shared helpers for flow-companion scripts. Sourced, never executed directly.
set -euo pipefail

WORK_DIR="active-development"

die() { echo "ERROR: $*" >&2; exit 1; }

require_tools() {
  local t; for t in "$@"; do command -v "$t" >/dev/null 2>&1 || die "missing tool: $t"; done
}

load_env() {
  [[ -f ./.env ]] || die ".env not found in $(pwd). Copy .env.example to .env and fill it in."
  local had_x=0; case $- in *x*) had_x=1;; esac; set +x
  # shellcheck disable=SC1091
  source ./.env
  (( had_x )) && set -x
  [[ -n "${FLOW_API_KEY:-}" ]] || die "FLOW_API_KEY is empty in .env"
  [[ -n "${FLOW_TENANT_ID:-}" ]] || die "FLOW_TENANT_ID is empty in .env"
  FLOW_BASE_URL="${FLOW_BASE_URL:-https://flow.boomi.com}"
  FLOW_BASE_URL="${FLOW_BASE_URL%/}"
  _write_headers
}

# Headers go through a private temp file so the key never appears in `ps` output or logs.
# Created once here, in the main shell (a subshell's EXIT trap would delete it too early).
_HDR_FILE=""
_write_headers() {
  _HDR_FILE="$(umask 077; mktemp)"
  trap 'rm -f "$_HDR_FILE"' EXIT
  local had_x=0; case $- in *x*) had_x=1;; esac; set +x
  {
    printf 'x-boomi-flow-api-key: %s\n' "$FLOW_API_KEY"
    printf 'ManyWhoTenant: %s\n' "$FLOW_TENANT_ID"
    printf 'User-Agent: flow-companion/0.3\n'
  } > "$_HDR_FILE"
  (( had_x )) && set -x
  return 0
}

# flow_api METHOD PATH [BODY_FILE] [CONTENT_TYPE] -> response body on stdout; exits on HTTP >= 400.
# On 401/403 stop: repeated bad-auth calls can lock the account.
flow_api() {
  local method="$1" path="$2" body="${3:-}" ctype="${4:-application/json}" out code
  out="$(mktemp)"
  local args=(-sS -X "$method" -H "@$_HDR_FILE" -H "Content-Type: $ctype" -o "$out" -w '%{http_code}' "${FLOW_BASE_URL}${path}")
  [[ -n "$body" ]] && args+=(--data-binary "@$body")
  code="$(curl "${args[@]}")" || { rm -f "$out"; die "request failed: $method $path"; }
  if [[ "$code" == 401 || "$code" == 403 ]]; then
    rm -f "$out"; die "HTTP $code on $method $path. Check FLOW_API_KEY / FLOW_TENANT_ID. Stop and fix credentials before retrying."
  fi
  if (( code >= 400 )); then
    echo "HTTP $code on $method $path" >&2; head -c 2000 "$out" >&2; echo >&2
    rm -f "$out"; exit 1
  fi
  cat "$out"; rm -f "$out"
}

# Current editing token for a flow (needed for flow-scoped elements: map, navigation, group).
editing_token() {
  flow_api GET "/api/draw/1/flow/$1" | jq -r '.editingToken // empty'
}

# Element kinds: which are flow-scoped (need flow id + editing token) and which are shared.
is_flow_scoped() { [[ "$1" == map || "$1" == navigation || "$1" == group ]]; }

element_path() { # element_path KIND [FLOW_ID] [ID]
  local kind="$1" flow="${2:-}" id="${3:-}" base
  if is_flow_scoped "$kind"; then
    [[ -n "$flow" ]] || die "$kind elements need --flow"
    local tok; tok="$(editing_token "$flow")"; [[ -n "$tok" ]] || die "no editingToken for flow $flow"
    base="/api/draw/1/flow/$flow/$tok/element/$kind"
  else
    case "$kind" in page|value|type|service|macro) base="/api/draw/1/element/$kind";;
      *) die "unknown element kind: $kind (map|navigation|group|page|value|type|service|macro)";; esac
  fi
  [[ -n "$id" ]] && echo "$base/$id" || echo "$base"
}

slug() { echo "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-|-$//g'; }
