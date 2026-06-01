# Настройки под выданный стенд

## Карта адресов

Заменить учебные адреса на адреса, выданные преподавателем.

| Роль | Учебный IP | Заменить на |
| --- | --- | --- |
| `zbx-server` | `192.168.56.10` | `<IP_ZBX_SERVER>` |
| `zbx-proxy` | `192.168.56.20` | `<IP_ZBX_PROXY>` |
| `srv1` | `192.168.56.31` | `<IP_SRV1>` |
| `srv2` | `192.168.56.32` | `<IP_SRV2>` |
| `snmp-emul` | `192.168.56.40` | `<IP_SNMP_EMUL>` |

## Файлы в репозитории

### Общие файлы

- `common/stand.md`
  - заменить все учебные IP в командах проверки;
  - заменить `http://192.168.56.10/zabbix` на `http://<IP_ZBX_SERVER>/zabbix`.

- `common/files/vendor_mib_probe.sh`
  - файл менять не нужно;
  - при запуске указывать `--host <IP_SNMP_EMUL>`;
  - при проверке другого vendor tree указывать `--enterprise <PEN>`.

### Лабораторная 01-1, proxy

- `labs/01-1-proxy-performance/README.md`
  - `Zabbix Server IP`: `<IP_ZBX_SERVER>`;
  - `Zabbix Proxy IP`: `<IP_ZBX_PROXY>`;
  - `Zabbix frontend`: `http://<IP_ZBX_SERVER>/zabbix`;
  - команды `ping`, `nc`, `zabbix_get`: заменить IP на адреса своего стенда;
  - UI host `srv1`: `Agent interface -> IP address = <IP_SRV1>`;
  - UI host `srv2`: `Agent interface -> IP address = <IP_SRV2>`;
  - UI host `srv1`, `srv2`: `Monitored by proxy = proxy-lab-01`.

- `labs/01-1-proxy-performance/files/zabbix_proxy.conf.lab.example`
  - `Hostname=proxy-lab-01`;
  - `Server=<IP_ZBX_SERVER>`;
  - `ProxyMode=0`.

- `labs/01-1-proxy-performance/files/check_proxy_lab.sh`
  - файл менять не нужно;
  - запускать так:

```bash
./check_proxy_lab.sh <IP_ZBX_SERVER> <IP_SRV1> <IP_SRV2>
```

- `labs/01-1-proxy-performance/files/api_count_items.sh`
  - файл менять не нужно;
  - запускать с URL своего server:

```bash
ZABBIX_URL='http://<IP_ZBX_SERVER>/zabbix' ZABBIX_TOKEN='<TOKEN>' ./api_count_items.sh srv1 srv2
```

### Лабораторная 01-2, TimescaleDB

- `labs/01-2-timescaledb/README.md`
  - если используется URL frontend, заменить на `http://<IP_ZBX_SERVER>/zabbix`.

### Лабораторная 02-1, TLS

- `labs/02-1-tls/README.md`
  - `Frontend IP`: `<IP_ZBX_SERVER>`;
  - `server.ext`: `subjectAltName = DNS:zbx-server.lab.local,DNS:zbx-server,IP:<IP_ZBX_SERVER>`;
  - `proxy.ext`: `subjectAltName = DNS:zbx-proxy.lab.local,DNS:zbx-proxy,IP:<IP_ZBX_PROXY>`;
  - `scp ... root@<IP_ZBX_PROXY>:/tmp/`.
  - для PSK-варианта проверить `Server=<IP_ZBX_SERVER>` в `/etc/zabbix/zabbix_proxy.conf`;
  - для PSK-варианта в UI proxy указать `PSK identity=proxy-lab-01-psk` и PSK value из `/etc/zabbix/ssl/proxy-lab-01.psk`.

- `labs/02-1-tls/files/zabbix-ssl.conf`
  - `ServerName zbx-server.lab.local`;
  - менять только если в стенде другое DNS-имя frontend.

- `labs/02-1-tls/files/zabbix_proxy_psk.conf.lab.example`
  - файл менять не нужно;
  - значения копировать в `/etc/zabbix/zabbix_proxy.conf` на `zbx-proxy`, если используется PSK вместо сертификатов.

### Лабораторная 02-2, RBAC/API/SIEM

- `labs/02-2-rbac-api-siem/README.md`
  - `ZABBIX_URL='http://<IP_ZBX_SERVER>/zabbix'`.

- `labs/02-2-rbac-api-siem/files/export_audit_sample.sh`
  - файл менять не нужно;
  - запускать с переменной:

```bash
ZABBIX_URL='http://<IP_ZBX_SERVER>/zabbix' ZABBIX_TOKEN='<TOKEN>' ./export_audit_sample.sh
```

- `labs/02-2-rbac-api-siem/files/mock_siem_receiver.py`
  - файл менять не нужно;
  - если receiver запускается не на локальной машине, в командах `curl` заменить `127.0.0.1` на `<IP_SIEM>`;
  - если включен firewall, открыть `8088/tcp`.

### Лабораторная 03-1, SNMPv3

- `labs/03-1-snmpv3-lld/README.md`
  - `SNMP device IP`: `<IP_SNMP_EMUL>`;
  - все команды `ping`, `nc`, `snmpwalk`, `snmpget`: заменить `192.168.56.40` на `<IP_SNMP_EMUL>`;
  - UI host `snmp-emul`: `SNMP interface -> IP address = <IP_SNMP_EMUL>`;
  - UI host `snmp-emul`: `Monitored by proxy = proxy-lab-01`.

- `labs/03-1-snmpv3-lld/files/snmpv3_commands.md`
  - заменить `192.168.56.40` на `<IP_SNMP_EMUL>` или выполнять команды с нужным IP вручную.

### Лабораторная 03-2, traps

- `labs/03-2-trap-pipeline/README.md`
  - `Trap receiver`: `<IP_ZBX_PROXY>`;
  - `Trap source`: `<IP_SNMP_EMUL>`;
  - все команды `snmptrap`: заменить `192.168.56.20` на `<IP_ZBX_PROXY>`;
  - проверки `ZBXTRAP`: ожидать `<IP_SNMP_EMUL>`;
  - UI host `snmp-emul`: `SNMP interface -> IP address = <IP_SNMP_EMUL>`;
  - UI host `snmp-emul`: `Monitored by proxy = proxy-lab-01`.

- `labs/03-2-trap-pipeline/files/send_test_traps.sh`
  - файл менять не нужно;
  - запускать так:

```bash
./send_test_traps.sh <IP_ZBX_PROXY> public all
```

## Файлы на ВМ

### `zbx-proxy`

Файл:

```text
/etc/zabbix/zabbix_proxy.conf
```

Параметры:

```text
Hostname=proxy-lab-01
Server=<IP_ZBX_SERVER>
ProxyMode=0
```

Для PSK server-proxy:

```text
TLSConnect=psk
TLSPSKIdentity=proxy-lab-01-psk
TLSPSKFile=/etc/zabbix/ssl/proxy-lab-01.psk
```

Для trap pipeline:

```text
StartSNMPTrapper=1
SNMPTrapperFile=/var/lib/zabbix/snmptraps/snmptraps.log
```

Файл:

```text
/etc/snmp/snmptrapd.conf
```

Параметры:

```text
disableAuthorization yes
authCommunity log,execute,net public
traphandle default /usr/local/bin/zabbix-trap-append.sh
```

Firewall:

```text
10051/tcp from <IP_ZBX_SERVER>
162/udp from <IP_SNMP_EMUL>
```

### `srv1`

Файл:

```text
/etc/zabbix/zabbix_agent2.conf
```

Параметры:

```text
Server=<IP_ZBX_PROXY>
ServerActive=<IP_ZBX_PROXY>
Hostname=srv1
```

Firewall:

```text
10050/tcp from <IP_ZBX_PROXY>
```

### `srv2`

Файл:

```text
/etc/zabbix/zabbix_agent2.conf
```

Параметры:

```text
Server=<IP_ZBX_PROXY>
ServerActive=<IP_ZBX_PROXY>
Hostname=srv2
```

Firewall:

```text
10050/tcp from <IP_ZBX_PROXY>
```

### `snmp-emul`

Файл:

```text
/etc/zabbix/zabbix_agent2.conf
```

Параметры, если agent используется:

```text
Server=<IP_ZBX_PROXY>
ServerActive=<IP_ZBX_PROXY>
Hostname=snmp-emul
```

Файл:

```text
/etc/snmp/snmpd.conf
```

Параметры SNMPv3:

```text
rouser zbxsnmp authPriv
```

Если в `snmpd.conf` есть ограничения по source IP или view, разрешить запросы от:

```text
<IP_ZBX_PROXY>
```

Firewall:

```text
161/udp from <IP_ZBX_PROXY>
```

### `zbx-server`

Zabbix UI:

```text
Administration -> Proxies -> proxy-lab-01
```

Поля:

```text
Proxy name: proxy-lab-01
Proxy mode: Active
```

Hosts:

```text
srv1      Monitored by proxy: proxy-lab-01, Agent interface IP: <IP_SRV1>
srv2      Monitored by proxy: proxy-lab-01, Agent interface IP: <IP_SRV2>
snmp-emul Monitored by proxy: proxy-lab-01, SNMP interface IP: <IP_SNMP_EMUL>
```

## Проверка

С `zbx-proxy`:

```bash
nc -zv <IP_ZBX_SERVER> 10051
zabbix_get -s <IP_SRV1> -k agent.ping
zabbix_get -s <IP_SRV2> -k agent.ping
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <IP_SNMP_EMUL> 1.3.6.1.2.1.1
```

С `snmp-emul`:

```bash
snmptrap -v 2c -c public <IP_ZBX_PROXY> '' 1.3.6.1.6.3.1.1.5.3
```

В Zabbix UI:

```text
Administration -> Proxies -> proxy-lab-01 -> Last seen обновляется
Data collection -> Hosts -> srv1/srv2/snmp-emul -> Monitored by proxy = proxy-lab-01
Monitoring -> Latest data -> srv1/srv2/snmp-emul есть свежие значения
```
