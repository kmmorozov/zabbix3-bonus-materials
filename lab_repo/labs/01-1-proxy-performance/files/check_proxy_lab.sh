#!/usr/bin/env bash
# Quick health check for laboratory 01-1.
# Run on zbx-proxy after configuring and starting Zabbix Proxy.
#
# Arguments:
#   $1 - Zabbix Server IP, default 192.168.56.10
#   $2 - srv1 IP, default 192.168.56.31
#   $3 - srv2 IP, default 192.168.56.32
#
# The script checks:
#   - network connectivity from proxy to server;
#   - TCP 10051 on server;
#   - Zabbix Agent availability on srv1 and srv2;
#   - proxy service status;
#   - last proxy log lines.
set -euo pipefail

# Lab defaults. Override by passing arguments.
server_ip="${1:-192.168.56.10}"
srv1_ip="${2:-192.168.56.31}"
srv2_ip="${3:-192.168.56.32}"

echo "== Proxy -> Server connectivity =="
# ICMP confirms basic routing.
ping -c 2 "${server_ip}"

# TCP 10051 is the Zabbix Server trapper/listener port.
nc -zv "${server_ip}" 10051

echo
echo "== Agent checks through proxy host =="
# agent.ping must return 1 when the agent is reachable.
zabbix_get -s "${srv1_ip}" -k agent.ping
zabbix_get -s "${srv2_ip}" -k agent.ping

# system.hostname confirms that values come from the expected hosts.
zabbix_get -s "${srv1_ip}" -k system.hostname
zabbix_get -s "${srv2_ip}" -k system.hostname

echo
echo "== Proxy service =="
# Service must be active after lab proxy configuration.
systemctl status zabbix-proxy --no-pager

echo
echo "== Last proxy log lines =="
# Look for proxy not found, cannot send proxy data, DB errors, TLS errors.
tail -n 50 /var/log/zabbix/zabbix_proxy.log
