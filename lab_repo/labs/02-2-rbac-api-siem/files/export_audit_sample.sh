#!/usr/bin/env bash
# Export recent Zabbix audit log entries to a JSON file.
# Used in laboratory 02-2 to demonstrate a simple SIEM handoff path.
#
# Required environment variables:
#   ZABBIX_URL   - frontend URL, for example http://192.168.56.10/zabbix
#   ZABBIX_TOKEN - API token with access to auditlog.get
#
# Output:
#   /var/tmp/zabbix_audit_sample.json
#
# Production note:
#   Real SIEM export should include pagination, time window control,
#   error handling, token rotation and transport security.
set -euo pipefail

# Stop if API details are missing.
if [ -z "${ZABBIX_URL:-}" ] || [ -z "${ZABBIX_TOKEN:-}" ]; then
  echo "Set ZABBIX_URL and ZABBIX_TOKEN." >&2
  exit 2
fi

# Zabbix JSON-RPC API endpoint.
api="${ZABBIX_URL%/}/api_jsonrpc.php"

# Lab output file. It is intentionally local and easy to inspect.
out="/var/tmp/zabbix_audit_sample.json"

# Request the latest 20 audit records. The exact fields depend on Zabbix version.
curl -sS -H "Authorization: Bearer ${ZABBIX_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"auditlog.get","params":{"output":"extend","sortfield":"clock","sortorder":"DESC","limit":20},"id":1}' \
  "${api}" > "${out}"

echo "Wrote ${out}"
