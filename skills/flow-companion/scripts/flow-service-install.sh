#!/usr/bin/env bash
# Usage: flow-service-install.sh "<connector name>" <service-url> [--yes]
# Installs a connector (service) in the tenant, e.g. a Boomi Integration Flow Service:
#   https://<runtime-host>/fs/<FlowService basePath>
# Steps: 1) ask Flow to discover the service's types and actions (nothing saved) and show them,
#        2) confirm, 3) save the service, 4) install it (Flow creates its types and actions).
# Credentials, if the service needs them, come from .env: FLOW_SERVICE_USER / FLOW_SERVICE_TOKEN
# (for a Boomi runtime: the shared web server user and token). They are never printed.
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq; load_env
yes=0; pos=()
for arg in "$@"; do [[ "$arg" == "--yes" ]] && yes=1 || pos+=("$arg"); done
name="${pos[0]:?usage: flow-service-install.sh \"<name>\" <url> [--yes]}"; uri="${pos[1]:?service url}"

if flow_api GET /api/draw/1/element/service | jq -e --arg n "$name" 'any(.[]; .developerName == $n)' >/dev/null; then
  die "a connector named '$name' already exists. Pick another name, or refresh it in Flow."
fi

body="$(umask 077; mktemp)"; trap 'rm -f "$body" "$_HDR_FILE"' EXIT
build_body() { # [id] -> writes the service element, with credentials if configured
  local had_x=0; case $- in *x*) had_x=1;; esac; set +x
  jq -n --arg n "$name" --arg u "$uri" --arg id "${1:-}" \
        --arg user "${FLOW_SERVICE_USER:-}" --arg pass "${FLOW_SERVICE_TOKEN:-}" '
    {id: (if $id == "" then null else $id end), developerName:$n, uri:$u, format:"json", elementType:"SERVICE",
     providesLogic:true, providesDatabase:false, providesViews:false, providesIdentity:false, providesSocial:false,
     providesFiles:false, providesVoting:false, providesLocation:false, providesListening:false,
     providesNotifications:false, configurationValues:[]}
    + (if $user != "" then {httpAuthenticationUsername:$user, httpAuthenticationPassword:$pass} else {} end)' > "$body"
  (( had_x )) && set -x; return 0
}

echo "Discovering types and actions at $uri ..."
build_body
disc="$(flow_api POST /api/draw/1/element/service/typesAndActions "$body")"
echo "$disc" | jq -r '
  "Actions:", (.actions[]? | "  - \(.developerName)  in: \([.serviceInputs[]?.developerName] | join(", "))  out: \([.serviceOutputs[]? | "\(.developerName) (\(.typeElementDeveloperName // .contentType))"] | join(", "))"),
  "Types:",   (.typeElements[]? | "  - \(.developerName)  (\(.properties | length) fields)")'
[[ "$(echo "$disc" | jq '[.actions[]?] | length')" -gt 0 ]] || die "the service reported no actions. Check the URL, that the Flow Service is deployed, and the credentials."

if (( ! yes )); then read -r -p "Install connector '$name' with these actions and types? [y/N] " ans; [[ "$ans" == [yY] ]] || { echo "Cancelled."; exit 1; }; fi

sid="$(flow_api POST /api/draw/1/element/service "$body" | jq -r '.id')"
[[ -n "$sid" && "$sid" != null ]] || die "saving the connector returned no id"
build_body "$sid"
flow_api POST /api/draw/1/element/service/install "$body" >/dev/null

echo "Installed connector '$name' with id $sid"
flow_api GET /api/draw/1/element/type | jq -r --arg s "$sid" '.[] | select(.serviceElementId == $s) | "  type \(.developerName): \(.id)"'
flow_api GET "/api/draw/1/element/service/$sid" | jq -r '.actions[]? | "  action \(.developerName) (uriPart \(.uriPart))"'
echo "Use the type id for list/object values (flow-build.py value --type list --type-element-id <id>)."
