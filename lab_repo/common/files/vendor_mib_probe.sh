#!/usr/bin/env bash
# Primary SNMP/MIB probe helper.
#
# Purpose:
#   Quickly inspect a new device before building a Zabbix template:
#   system tree, sysObjectID, IF-MIB, ENTITY-MIB, sensors, host resources,
#   UPS-MIB and optional vendor enterprise subtree.
#
# The script supports SNMPv3 authPriv and SNMPv2c for lab/demo use.
set -euo pipefail

# Defaults match the training SNMP emulator.
host=""
version="3"
community="public"
user="zbxsnmp"
auth_proto="SHA"
auth_pass="AuthPass123!"
priv_proto="AES"
priv_pass="PrivPass123!"
enterprise=""

usage() {
  cat <<'EOF'
Usage:
  vendor_mib_probe.sh --host <ip> [options]

Options:
  --version 3|2c
  --community <community>          SNMPv2c community, default public
  --user <user>                    SNMPv3 security name
  --auth-proto <SHA|MD5>
  --auth-pass <password>
  --priv-proto <AES|DES>
  --priv-pass <password>
  --enterprise <pen>               Private enterprise number to walk

Examples:
  ./vendor_mib_probe.sh --host 192.168.56.40 --version 3 --user zbxsnmp --auth-proto SHA --auth-pass 'AuthPass123!' --priv-proto AES --priv-pass 'PrivPass123!' --enterprise 8072
  ./vendor_mib_probe.sh --host 192.168.56.40 --version 2c --community public --enterprise 8072
EOF
}

# Parse command-line arguments.
while [ "$#" -gt 0 ]; do
  case "$1" in
    --host) host="$2"; shift 2 ;;
    --version) version="$2"; shift 2 ;;
    --community) community="$2"; shift 2 ;;
    --user) user="$2"; shift 2 ;;
    --auth-proto) auth_proto="$2"; shift 2 ;;
    --auth-pass) auth_pass="$2"; shift 2 ;;
    --priv-proto) priv_proto="$2"; shift 2 ;;
    --priv-pass) priv_pass="$2"; shift 2 ;;
    --enterprise) enterprise="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

# Device address is required.
if [ -z "${host}" ]; then
  echo "Missing --host" >&2
  usage >&2
  exit 2
fi

# Build snmpwalk/snmpget command arrays.
# Arrays preserve spaces and special characters in passwords.
if [ "${version}" = "3" ]; then
  snmp_base=(snmpwalk -v3 -l authPriv -u "${user}" -a "${auth_proto}" -A "${auth_pass}" -x "${priv_proto}" -X "${priv_pass}" "${host}")
  snmp_get=(snmpget -v3 -l authPriv -u "${user}" -a "${auth_proto}" -A "${auth_pass}" -x "${priv_proto}" -X "${priv_pass}" "${host}")
elif [ "${version}" = "2c" ]; then
  snmp_base=(snmpwalk -v2c -c "${community}" "${host}")
  snmp_get=(snmpget -v2c -c "${community}" "${host}")
else
  echo "Unsupported --version: ${version}" >&2
  exit 2
fi

run_walk() {
  local title="$1"
  local oid="$2"
  echo
  echo "== ${title}: ${oid} =="
  # Limit output to keep baseline probe readable.
  "${snmp_base[@]}" "${oid}" | head -n 30 || true
}

run_get() {
  local title="$1"
  local oid="$2"
  echo
  echo "== ${title}: ${oid} =="
  "${snmp_get[@]}" "${oid}" || true
}

# sysObjectID identifies vendor/model branch.
run_get "sysObjectID" "1.3.6.1.2.1.1.2.0"

# SNMPv2-MIB::system: identity and uptime.
run_walk "system" "1.3.6.1.2.1.1"

# IF-MIB: interface names, status and 64-bit counters.
run_walk "ifDescr" "1.3.6.1.2.1.2.2.1.2"
run_walk "ifOperStatus" "1.3.6.1.2.1.2.2.1.8"
run_walk "ifHCInOctets" "1.3.6.1.2.1.31.1.1.1.6"

# ENTITY-MIB inventory.
run_walk "entity physical description" "1.3.6.1.2.1.47.1.1.1.1.2"

# ENTITY-SENSOR-MIB sensor table.
run_walk "entity sensors" "1.3.6.1.2.1.99.1.1.1"

# HOST-RESOURCES-MIB for server-like devices.
run_walk "host resources" "1.3.6.1.2.1.25"

# UPS-MIB for UPS/PDU/power devices.
run_walk "UPS-MIB" "1.3.6.1.2.1.33"

# Optional private enterprise subtree.
if [ -n "${enterprise}" ]; then
  run_walk "vendor enterprise tree ${enterprise}" "1.3.6.1.4.1.${enterprise}"
fi
