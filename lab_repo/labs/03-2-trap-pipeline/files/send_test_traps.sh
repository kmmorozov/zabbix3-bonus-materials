#!/usr/bin/env bash
# Send training SNMP traps for laboratory 03-2.
#
# Arguments:
#   $1 - trap receiver IP, default 192.168.56.20
#   $2 - community, default public
#   $3 - scenario: linkDown, powerLost, tempHigh, all
#
# Run on snmp-emul after snmptrapd and Zabbix trapper are configured on zbx-proxy.
set -euo pipefail

# Lab defaults.
trap_receiver="${1:-192.168.56.20}"
community="${2:-public}"
scenario="${3:-all}"

send_link_down() {
  # Standard SNMPv2 linkDown notification.
  # Trap OID: 1.3.6.1.6.3.1.1.5.3 = SNMPv2-MIB::linkDown
  # Varbinds:
  #   ifIndex.2      -> interface index 2
  #   ifDescr.2      -> interface description
  #   ifOperStatus.2 -> down(2)
  snmptrap -v 2c -c "${community}" "${trap_receiver}" '' 1.3.6.1.6.3.1.1.5.3 \
    1.3.6.1.2.1.2.2.1.1.2 i 2 \
    1.3.6.1.2.1.2.2.1.2.2 s "GigabitEthernet0/2" \
    1.3.6.1.2.1.2.2.1.8.2 i 2
}

send_power_lost() {
  # Training enterprise trap for UPS power loss.
  # Base branch: 1.3.6.1.4.1.8072.9999.1
  # This is not a standard MIB object; it is a lab payload for normalization.
  snmptrap -v 2c -c "${community}" "${trap_receiver}" '' 1.3.6.1.4.1.8072.9999.1 \
    1.3.6.1.4.1.8072.9999.1.1 s "ups-01" \
    1.3.6.1.4.1.8072.9999.1.2 s "powerLost" \
    1.3.6.1.4.1.8072.9999.1.3 s "critical" \
    1.3.6.1.4.1.8072.9999.1.4 s "input-power"
}

send_temp_high() {
  # Training enterprise trap for high temperature.
  # Base branch: 1.3.6.1.4.1.8072.9999.2
  # This is not a standard MIB object; it is a lab payload for normalization.
  snmptrap -v 2c -c "${community}" "${trap_receiver}" '' 1.3.6.1.4.1.8072.9999.2 \
    1.3.6.1.4.1.8072.9999.2.1 s "sensor-room-01" \
    1.3.6.1.4.1.8072.9999.2.2 s "tempHigh" \
    1.3.6.1.4.1.8072.9999.2.3 i 42 \
    1.3.6.1.4.1.8072.9999.2.4 s "temperature"
}

# Dispatch requested test scenario.
case "${scenario}" in
  linkDown)
    send_link_down
    ;;
  powerLost)
    send_power_lost
    ;;
  tempHigh)
    send_temp_high
    ;;
  all)
    send_link_down
    send_power_lost
    send_temp_high
    ;;
  *)
    echo "Usage: $0 [trap_receiver] [community] [linkDown|powerLost|tempHigh|all]" >&2
    exit 2
    ;;
esac
