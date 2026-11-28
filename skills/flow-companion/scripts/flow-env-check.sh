#!/usr/bin/env bash
# Usage: flow-env-check.sh [--test-connection]
# Checks .env and tools; with --test-connection makes one read-only call (list flows).
source "$(dirname "$0")/flow-common.sh"
require_tools curl jq python3
load_env
echo "OK: .env loaded (tenant ${FLOW_TENANT_ID:0:8}…, host $FLOW_BASE_URL)"
if [[ "${1:-}" == "--test-connection" ]]; then
  n="$(flow_api GET /api/draw/1/flow | jq 'length')"
  echo "OK: connected, $n flow(s) visible in this tenant"
fi
