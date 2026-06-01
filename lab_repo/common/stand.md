# Общая схема стенда

## ВМ и адреса

- `zbx-server.lab.local`, IP `192.168.56.10`
- `zbx-proxy.lab.local`, IP `192.168.56.20`
- `srv1.lab.local`, IP `192.168.56.31`
- `srv2.lab.local`, IP `192.168.56.32`
- `snmp-emul.lab.local`, IP `192.168.56.40`

## Как заменить IP под выданный стенд

Перед началом лабораторных работ заполните свою карту адресов:

```text
zbx-server:
zbx-proxy:
srv1:
srv2:
snmp-emul:
```

Затем замените учебные адреса во всех инструкциях:

- `192.168.56.10` заменить на IP вашей ВМ `zbx-server`;
- `192.168.56.20` заменить на IP вашей ВМ `zbx-proxy`;
- `192.168.56.31` заменить на IP вашей ВМ `srv1`;
- `192.168.56.32` заменить на IP вашей ВМ `srv2`;
- `192.168.56.40` заменить на IP вашей ВМ `snmp-emul`.

Где обязательно менять:

- команды подключения: `ssh`, `ping`, `nc`, `curl`, `scp`;
- команды SNMP: `snmpwalk`, `snmpget`, `snmptrap`;
- Zabbix UI: поля `IP address` у Agent interface и SNMP interface;
- Zabbix UI: URL frontend, если вводится вручную;
- proxy config: `Server=<IP_ZBX_SERVER>`;
- TLS SAN: `IP:<IP_ZBX_SERVER>` и `IP:<IP_ZBX_PROXY>` в extension-файлах сертификатов;
- helper-скрипты: аргументы запуска или переменные окружения, описанные в лабораторных.

Если в вашем стенде используются DNS-имена вместо IP, сначала проверьте резолвинг:

```bash
getent hosts zbx-server zbx-proxy srv1 srv2 snmp-emul
```

Если команда не возвращает правильные адреса, используйте IP напрямую или исправьте `/etc/hosts` на всех ВМ.

## Роли

### `zbx-server`

Используется для:

- Zabbix Server;
- Zabbix Web frontend;
- PostgreSQL backend;
- лабораторной работы по TimescaleDB;
- лабораторной работы по HTTPS frontend;
- лабораторных по RBAC, API и audit.

### `zbx-proxy`

Используется для:

- настройки Zabbix Proxy с нуля;
- перевода `srv1`, `srv2` и `snmp-emul` на сбор через proxy;
- диагностики proxy log;
- лабораторной по TLS server-proxy;
- лабораторной по trap pipeline.

### `srv1` и `srv2`

Используются как обычные monitored Linux hosts:

- Zabbix Agent2 уже установлен baseline-подготовкой;
- agent разрешает подключения от `zbx-server` и `zbx-proxy`;
- в лабораторной 01-1 оба host переводятся на сбор через proxy.

### `snmp-emul`

Используется как эмулятор:

- SNMPv3 device для polling;
- источник SNMP traps;
- учебная имитация инженерных устройств: UPS, sensor, power, temperature.

## Базовые учетные данные

Используются только в изолированном учебном стенде.

- Zabbix UI URL: `http://192.168.56.10/zabbix`
- Zabbix admin login: `Admin`
- Zabbix initial password: `zabbix`
- PostgreSQL DB: `zabbix`
- PostgreSQL user: `zabbix`
- PostgreSQL password: `zabbix_lab_2026`
- SNMPv3 user: `zbxsnmp`
- SNMPv3 auth protocol: `SHA`
- SNMPv3 auth password: `AuthPass123!`
- SNMPv3 privacy protocol: `AES`
- SNMPv3 privacy password: `PrivPass123!`
- SNMP trap community for lab: `public`

## Проверка готовности перед лабораторными

Выполнить на рабочей станции:

```bash
ssh rocky@192.168.56.10 hostname
ssh rocky@192.168.56.20 hostname
ssh rocky@192.168.56.31 hostname
ssh rocky@192.168.56.32 hostname
ssh rocky@192.168.56.40 hostname
```

Ожидаемый результат:

- SSH работает на всех ВМ;
- имена соответствуют ролям.

Выполнить на `zbx-server`:

```bash
systemctl status zabbix-server --no-pager
systemctl status postgresql --no-pager
systemctl status httpd --no-pager
systemctl status php-fpm --no-pager
ss -ltnp | grep -E ':80|:10051|:5432'
```

Ожидаемый результат:

- `zabbix-server` active;
- `postgresql` active;
- `httpd` active;
- `php-fpm` active;
- порт `80/tcp` слушает web frontend;
- порт `10051/tcp` слушает Zabbix Server;
- порт `5432/tcp` слушает PostgreSQL локально.

Открыть в браузере:

```text
http://192.168.56.10/zabbix
```

Ожидаемый результат:

- открывается Zabbix frontend;
- можно войти под `Admin`.

Выполнить на `zbx-proxy`:

```bash
systemctl status zabbix-proxy --no-pager || true
systemctl is-enabled zabbix-proxy || true
rpm -qa | grep zabbix-proxy
```

Ожидаемый результат до лабораторной 01-1:

- пакет `zabbix-proxy-sqlite3` установлен;
- сервис `zabbix-proxy` может быть остановлен и disabled;
- это нормально, proxy будет настраиваться в лабораторной.

Выполнить на `zbx-proxy`:

```bash
zabbix_get -s 192.168.56.31 -k agent.ping
zabbix_get -s 192.168.56.32 -k agent.ping
```

Ожидаемый результат:

```text
1
1
```

Выполнить на `zbx-proxy`:

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.1
```

Ожидаемый результат:

- выводятся стандартные SNMP system OID;
- есть `sysDescr`, `sysObjectID`, `sysUpTime`, `sysName`.

## Правила оформления результата

Для каждой лабораторной рекомендуется вести короткий протокол:

```text
Лабораторная:
Дата:
Слушатель:
Что настроено:
Какие IP использованы:
Какие UI-поля заполнены:
Какие проверки успешны:
Ошибки и исправления:
Итоговый вывод:
```
