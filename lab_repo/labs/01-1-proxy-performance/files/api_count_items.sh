#!/usr/bin/env bash
# Count enabled items for one or more Zabbix hosts through JSON-RPC API.
# Used in laboratory 01-1 for basic vps estimation.
#
# Required environment variables:
#   ZABBIX_URL   - frontend URL, for example http://192.168.56.10/zabbix
#   ZABBIX_TOKEN - API token copied from Zabbix UI
#
# Usage:
#   ZABBIX_URL='http://192.168.56.10/zabbix' ZABBIX_TOKEN='<token>' ./api_count_items.sh srv1 srv2
#
# This script intentionally uses curl and simple text extraction so it can run
# on a minimal lab system without jq.
set -euo pipefail

# Fail early if API access details are missing.
if [ -z "${ZABBIX_URL:-}" ] || [ -z "${ZABBIX_TOKEN:-}" ]; then
  echo "Set ZABBIX_URL and ZABBIX_TOKEN." >&2
  echo "Example:" >&2
  echo "ZABBIX_URL='http://192.168.56.10/zabbix' ZABBIX_TOKEN='<token>' $0 srv1 srv2" >&2
  exit 2
fi

# At least one Zabbix host name must be provided.
if [ "$#" -eq 0 ]; then
  echo "Usage: $0 <host1> [host2 ...]" >&2
  exit 2
fi

# Build JSON-RPC API endpoint from the frontend URL.
api="${ZABBIX_URL%/}/api_jsonrpc.php"

for host in "$@"; do
  # Resolve host name to hostid.
  hostid="$(
    curl -sS -H "Authorization: Bearer ${ZABBIX_TOKEN}" -H "Content-Type: application/json" \
      -d "{\"jsonrpc\":\"2.0\",\"method\":\"host.get\",\"params\":{\"output\":[\"hostid\"],\"filter\":{\"host\":[\"${host}\"]}},\"id\":1}" \
      "${api}" | sed -n 's/.*"hostid":"\([^"]*\)".*/\1/p'
  )"

  if [ -z "${hostid}" ]; then
    echo "Host: ${host}"
    echo "Host ID: not found"
    echo
    continue
  fi

  # Count enabled items. Zabbix item status 0 means enabled.
  count="$(
    curl -sS -H "Authorization: Bearer ${ZABBIX_TOKEN}" -H "Content-Type: application/json" \
      -d "{\"jsonrpc\":\"2.0\",\"method\":\"item.get\",\"params\":{\"countOutput\":true,\"hostids\":[\"${hostid}\"],\"filter\":{\"status\":\"0\"}},\"id\":2}" \
      "${api}" | sed -n 's/.*"result":"\{0,1\}\([0-9]*\)"\{0,1\}.*/\1/p'
  )"

  echo "Host: ${host}"
  echo "Host ID: ${hostid}"
  echo "Enabled items: ${count:-unknown}"
  echo
done
