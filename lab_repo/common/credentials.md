# Сводный файл учетных данных

## Доступ к ВМ

| Назначение | Логин | Пароль |
| --- | --- | --- |
| SSH на все ВМ стенда | `root` | `password` |

## Zabbix UI

| Пользователь | Пароль | Где используется |
| --- | --- | --- |
| `Admin` | `zabbix` | первичный вход в Zabbix frontend |
| `noc01` | `LabPassword123!` | лабораторная RBAC |
| `devops01` | `LabPassword123!` | лабораторная RBAC |
| `secops01` | `LabPassword123!` | лабораторная RBAC |
| `auditor01` | `LabPassword123!` | лабораторная RBAC |
| `api-automation` | `LabPassword123!` | API token, audit export |

## Zabbix API

| Параметр | Значение |
| --- | --- |
| `ZABBIX_URL` | `http://<IP_ZBX_SERVER>/zabbix` |
| `ZABBIX_TOKEN` | token создается в лабораторной 02-2 |
| Token name | `lab-api-automation` |
| Token user | `api-automation` |

## Mock SIEM

| Параметр | Значение |
| --- | --- |
| URL на той же ВМ | `http://127.0.0.1:8088` |
| URL на отдельной ВМ | `http://<IP_SIEM>:8088` |
| Health endpoint | `/health` |
| Events endpoint | `/events` |
| Output file | `/var/tmp/mock_siem_events.ndjson` |
| Authentication | не используется |

## PostgreSQL / Zabbix DB

| Параметр | Значение |
| --- | --- |
| DB name | `zabbix` |
| DB user | `zabbix` |
| DB password | `zabbix_lab_2026` |
| DB host | `127.0.0.1` |
| DB port | `5432` |

## SNMPv3

| Параметр | Значение |
| --- | --- |
| SNMP version | `SNMPv3` |
| Security name | `zbxsnmp` |
| Security level | `authPriv` |
| Authentication protocol | `SHA` |
| Authentication passphrase | `AuthPass123!` |
| Privacy protocol | `AES` |
| Privacy passphrase | `PrivPass123!` |
| SNMP port | `161/udp` |

## SNMP traps

| Параметр | Значение |
| --- | --- |
| Trap community | `public` |
| Trap receiver | `<IP_ZBX_PROXY>` |
| Trap source | `<IP_SNMP_EMUL>` |
| Trap port | `162/udp` |
| Zabbix trap file | `/var/lib/zabbix/snmptraps/snmptraps.log` |

## Zabbix Proxy

| Параметр | Значение |
| --- | --- |
| Proxy name | `proxy-lab-01` |
| Proxy mode | `Active` |
| `Hostname` in `zabbix_proxy.conf` | `proxy-lab-01` |
| `Server` in `zabbix_proxy.conf` | `<IP_ZBX_SERVER>` |
| `ProxyMode` in `zabbix_proxy.conf` | `0` |

## TLS

| Файл | Пароль |
| --- | --- |
| `rootCA.key` | без passphrase |
| `server.key` | без passphrase |
| `proxy.key` | без passphrase |

## Zabbix server-proxy PSK

| Параметр | Значение |
| --- | --- |
| PSK identity | `proxy-lab-01-psk` |
| PSK file on `zbx-proxy` | `/etc/zabbix/ssl/proxy-lab-01.psk` |
| PSK value | генерируется командой `openssl rand -hex 32` |
| Proxy config | `TLSConnect=psk` |
| UI field | `Connections from proxy = PSK` |
