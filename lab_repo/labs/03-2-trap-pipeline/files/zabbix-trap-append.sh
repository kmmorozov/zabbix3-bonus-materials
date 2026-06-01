#!/usr/bin/env bash
# Handler for snmptrapd used in laboratory 03-2.
#
# snmptrapd sends the raw trap text to this script via stdin.
# The script appends one line to Zabbix SNMPTrapperFile in the format:
#
#   <timestamp> ZBXTRAP <source_ip> <payload>
#
# Zabbix requires the "ZBXTRAP <source_ip>" marker to match a trap
# to a host interface in the frontend.
set -euo pipefail

# File read by Zabbix proxy when StartSNMPTrapper=1.
log_file="/var/lib/zabbix/snmptraps/snmptraps.log"

# Temporary file keeps the original multiline trap while we extract source IP.
tmp_file="$(mktemp)"

# Read full trap payload from snmptrapd stdin.
cat > "${tmp_file}"

# Net-SNMP output format can vary. Source IP is usually in the first lines.
first_line="$(sed -n '1p' "${tmp_file}")"
second_line="$(sed -n '2p' "${tmp_file}")"

# Extract first IPv4 address from the first two lines.
source_ip="$(printf '%s\n%s\n' "${first_line}" "${second_line}" | grep -Eo '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -n 1 || true)"

# Fallback keeps the trap visible even if source IP was not parsed.
if [ -z "${source_ip}" ]; then
  source_ip="${first_line:-unknown}"
fi

# Convert multiline trap payload to one compact line for Zabbix log item.
payload="$(tr '\n' ' ' < "${tmp_file}" | sed 's/[[:space:]]\+/ /g')"

# Append in Zabbix trapper format.
printf '%s ZBXTRAP %s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "${source_ip}" "${payload}" >> "${log_file}"

# Cleanup temporary file.
rm -f "${tmp_file}"
