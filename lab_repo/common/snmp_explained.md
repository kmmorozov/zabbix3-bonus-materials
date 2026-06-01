# SNMP: что это, зачем нужен и как работает

## Коротко

SNMP, Simple Network Management Protocol, это протокол для мониторинга и управления устройствами по сети.

В мониторинге Zabbix SNMP чаще всего используется для оборудования, на котором нельзя поставить обычный Zabbix Agent:

- коммутаторы;
- маршрутизаторы;
- межсетевые экраны;
- точки доступа;
- UPS;
- PDU;
- датчики температуры, влажности, питания;
- инженерные контроллеры;
- аппаратные серверные модули, если они отдают данные через SNMP.

SNMP позволяет получать значения вроде:

- имя устройства;
- uptime;
- состояние интерфейсов;
- входящий и исходящий трафик;
- ошибки на портах;
- температуру;
- состояние вентиляторов;
- состояние блоков питания;
- заряд батареи UPS;
- события `linkDown`, `powerLost`, `tempHigh`.

## Основная идея

SNMP работает по модели:

```text
Monitoring system -> SNMP request -> Device SNMP agent
Monitoring system <- SNMP response <- Device SNMP agent
```

В стенде курса роль monitoring system выполняет Zabbix через `zbx-proxy`.

```text
Zabbix Server -> Zabbix Proxy -> SNMP device
```

В лабораторных работах:

- `zbx-server` хранит конфигурацию, history, triggers и показывает frontend;
- `zbx-proxy` выполняет SNMP polling и принимает traps;
- `snmp-emul` изображает сетевое или инженерное устройство.

## SNMP polling

Polling означает, что Zabbix сам периодически спрашивает устройство.

Пример:

```text
zbx-proxy спрашивает snmp-emul:
"Какой у тебя sysName?"

snmp-emul отвечает:
"snmp-emul.lab.local"
```

Команда:

```bash
snmpget -v3 -l authPriv \
  -u zbxsnmp \
  -a SHA -A 'AuthPass123!' \
  -x AES -X 'PrivPass123!' \
  <IP_SNMP_EMUL> \
  1.3.6.1.2.1.1.5.0
```

OID `1.3.6.1.2.1.1.5.0` означает `sysName.0`.

В Zabbix polling превращается в item типа `SNMP agent`.

Пример item:

```text
Name: SNMP System Name
Type: SNMP agent
Key: snmp.sysName
SNMP OID: 1.3.6.1.2.1.1.5.0
Type of information: Text
Update interval: 1m
```

## SNMP trap

Trap означает, что устройство само отправляет событие в сторону receiver.

```text
SNMP device -> trap -> trap receiver
```

Polling задает вопрос. Trap сообщает о событии без вопроса.

Пример:

```text
Интерфейс упал.
Устройство отправляет trap linkDown.
```

Команда в лаборатории:

```bash
snmptrap -v 2c -c public <IP_ZBX_PROXY> '' 1.3.6.1.6.3.1.1.5.3
```

OID `1.3.6.1.6.3.1.1.5.3` означает стандартный trap `linkDown`.

В стенде trap принимает `snmptrapd` на `zbx-proxy`, затем handler пишет событие в файл:

```text
/var/lib/zabbix/snmptraps/snmptraps.log
```

Zabbix Proxy читает этот файл, если в `/etc/zabbix/zabbix_proxy.conf` включено:

```text
StartSNMPTrapper=1
SNMPTrapperFile=/var/lib/zabbix/snmptraps/snmptraps.log
```

## Polling и traps: разница

| Сценарий | Polling | Trap |
| --- | --- | --- |
| Кто начинает обмен | Zabbix | Устройство |
| Порт на устройстве | `161/udp` | не основной |
| Порт на receiver | не основной | `162/udp` |
| Что удобно получать | регулярные метрики | события |
| Примеры | traffic, uptime, temperature | linkDown, powerLost |
| Риск | слишком частый опрос нагружает устройство | trap можно потерять при сетевой проблеме |

Обычно используют оба подхода:

- polling показывает текущее состояние;
- traps ускоряют обнаружение важных событий.

## SNMP agent

SNMP agent - это процесс на устройстве, который отвечает на SNMP-запросы.

На Linux это часто `snmpd`.

В лабораторном стенде `snmp-emul` отвечает на SNMPv3-запросы от `zbx-proxy`.

Минимальные условия:

- `snmpd` запущен;
- firewall пропускает `161/udp`;
- SNMPv3 user существует;
- Zabbix Proxy разрешен как источник запросов;
- OID доступны через view/permissions.

Проверка с `zbx-proxy`:

```bash
snmpwalk -v3 -l authPriv \
  -u zbxsnmp \
  -a SHA -A 'AuthPass123!' \
  -x AES -X 'PrivPass123!' \
  <IP_SNMP_EMUL> \
  1.3.6.1.2.1.1
```

Если команда не отвечает, Zabbix тоже не сможет опросить устройство.

## SNMP manager

SNMP manager - это система, которая опрашивает устройство.

В классической схеме:

```text
SNMP manager = Zabbix Server или Zabbix Proxy
SNMP agent   = устройство
```

В этом курсе SNMP manager для лабораторных работ - `zbx-proxy`.

Это важно: если host в Zabbix настроен `Monitored by proxy = proxy-lab-01`, то SNMP-запросы идут не с `zbx-server`, а с `zbx-proxy`.

Значит, на `snmp-emul` нужно разрешать SNMP именно от `<IP_ZBX_PROXY>`.

## OID

OID, Object Identifier, это числовой адрес объекта в SNMP-дереве.

Пример:

```text
1.3.6.1.2.1.1.5.0
```

Этот OID означает:

```text
SNMPv2-MIB::sysName.0
```

Разбор:

| Часть | Значение |
| --- | --- |
| `1.3.6.1.2.1` | standard MIB-2 |
| `1.3.6.1.2.1.1` | system |
| `1.3.6.1.2.1.1.5` | sysName |
| `.0` | scalar instance |

Scalar OID обычно заканчивается на `.0`.

Table OID заканчивается индексом строки.

Пример interface table:

```text
1.3.6.1.2.1.2.2.1.2.2
```

Здесь:

- `1.3.6.1.2.1.2.2.1.2` - `ifDescr`;
- последний `.2` - индекс интерфейса.

## MIB

MIB, Management Information Base, это описание OID.

MIB объясняет:

- как называется объект;
- какой у него numeric OID;
- какой тип данных возвращается;
- read-only объект или writable;
- это scalar или table;
- какие enum-значения возможны;
- что означает объект.

Пример:

```text
IF-MIB::ifOperStatus
OID: 1.3.6.1.2.1.2.2.1.8
```

Значения:

```text
1 = up
2 = down
3 = testing
4 = unknown
5 = dormant
6 = notPresent
7 = lowerLayerDown
```

Zabbix может использовать MIB names, но в лабораторных работах лучше указывать numeric OID. Numeric OID не зависит от того, установлены ли MIB-файлы на конкретной Linux-машине.

## Стандартные OID, которые проверяют первыми

| Что проверить | Numeric OID |
| --- | --- |
| system tree | `1.3.6.1.2.1.1` |
| sysDescr | `1.3.6.1.2.1.1.1.0` |
| sysObjectID | `1.3.6.1.2.1.1.2.0` |
| sysUpTime | `1.3.6.1.2.1.1.3.0` |
| sysName | `1.3.6.1.2.1.1.5.0` |
| interfaces | `1.3.6.1.2.1.2.2` |
| interface description | `1.3.6.1.2.1.2.2.1.2` |
| interface operational status | `1.3.6.1.2.1.2.2.1.8` |
| interface in octets, 32-bit | `1.3.6.1.2.1.2.2.1.10` |
| interface out octets, 32-bit | `1.3.6.1.2.1.2.2.1.16` |
| interface name | `1.3.6.1.2.1.31.1.1.1.1` |
| interface in octets, 64-bit | `1.3.6.1.2.1.31.1.1.1.6` |
| interface out octets, 64-bit | `1.3.6.1.2.1.31.1.1.1.10` |
| inventory | `1.3.6.1.2.1.47` |
| sensors | `1.3.6.1.2.1.99` |
| host resources | `1.3.6.1.2.1.25` |
| UPS | `1.3.6.1.2.1.33` |

Подробный список MIB/OID:

```text
lab_repo/common/mib_reference.md
```

## SNMP versions

### SNMPv1

Старая версия. В современных стендах обычно не используется.

### SNMPv2c

Использует community string.

Пример:

```bash
snmpwalk -v2c -c public <IP_DEVICE> 1.3.6.1.2.1.1
```

Минусы:

- community передается без шифрования;
- нет нормальной проверки пользователя;
- подходит только для изолированной лаборатории или устаревших устройств.

### SNMPv3

Рекомендуемый вариант.

SNMPv3 добавляет:

- username;
- authentication;
- privacy encryption;
- security level.

В лаборатории используется:

```text
Security name: zbxsnmp
Security level: authPriv
Authentication protocol: SHA
Authentication passphrase: AuthPass123!
Privacy protocol: AES
Privacy passphrase: PrivPass123!
```

Команда:

```bash
snmpwalk -v3 -l authPriv \
  -u zbxsnmp \
  -a SHA -A 'AuthPass123!' \
  -x AES -X 'PrivPass123!' \
  <IP_SNMP_EMUL> \
  1.3.6.1.2.1.1
```

## Security levels в SNMPv3

| Уровень | Authentication | Encryption | Использование |
| --- | --- | --- | --- |
| `noAuthNoPriv` | нет | нет | не использовать для нормального мониторинга |
| `authNoPriv` | есть | нет | редко, если encryption недоступен |
| `authPriv` | есть | есть | рекомендуемый вариант |

В курсе используется `authPriv`.

## Как Zabbix использует SNMP

В Zabbix SNMP-настройки находятся в двух местах:

- interface host;
- item.

Для host `snmp-emul`:

```text
Host name: snmp-emul
Monitored by proxy: proxy-lab-01
Interface type: SNMP
IP address: <IP_SNMP_EMUL>
Port: 161
SNMP version: SNMPv3
Security name: zbxsnmp
Security level: authPriv
Authentication protocol: SHA
Authentication passphrase: AuthPass123!
Privacy protocol: AES
Privacy passphrase: PrivPass123!
```

Для item:

```text
Type: SNMP agent
SNMP OID: 1.3.6.1.2.1.1.5.0
Key: snmp.sysName
Type of information: Text
```

Если host настроен через proxy, то проверять CLI-команды нужно с `zbx-proxy`, а не с `zbx-server`.

## LLD по SNMP

LLD, Low-Level Discovery, нужна для автоматического обнаружения объектов.

В SNMP это особенно полезно для таблиц:

- интерфейсы;
- VLAN;
- sensors;
- disks;
- power supplies;
- fans.

Пример:

```text
Zabbix делает walk по ifDescr.
Находит индексы 1, 2, 3, 4.
Для каждого индекса создает items по prototypes.
```

OID:

```text
ifDescr:       1.3.6.1.2.1.2.2.1.2
ifOperStatus: 1.3.6.1.2.1.2.2.1.8
ifHCInOctets: 1.3.6.1.2.1.31.1.1.1.6
```

Если interface index `2`, то конкретные OID:

```text
ifDescr.2       = 1.3.6.1.2.1.2.2.1.2.2
ifOperStatus.2  = 1.3.6.1.2.1.2.2.1.8.2
ifHCInOctets.2  = 1.3.6.1.2.1.31.1.1.1.6.2
```

## Почему важен proxy

Proxy нужен, когда:

- monitored devices находятся в отдельной сети;
- server не должен напрямую ходить ко всем устройствам;
- нужно разгрузить Zabbix Server;
- нужно собирать данные рядом с источниками;
- нужно принимать traps локально;
- нужно уменьшить зависимость от канала между площадкой и server.

В лаборатории proxy выполняет сразу несколько ролей:

- опрашивает `srv1` и `srv2` через agent;
- опрашивает `snmp-emul` через SNMP;
- принимает SNMP traps;
- отправляет собранные данные на `zbx-server`.

Правильная схема:

```text
srv1/srv2/snmp-emul -> zbx-proxy -> zbx-server
```

В Zabbix UI у hosts должно быть:

```text
Monitored by proxy: proxy-lab-01
```

## Firewall и порты

| Направление | Порт | Назначение |
| --- | --- | --- |
| `zbx-proxy -> snmp-emul` | `161/udp` | SNMP polling |
| `snmp-emul -> zbx-proxy` | `162/udp` | SNMP traps |
| `zbx-proxy -> zbx-server` | `10051/tcp` | active proxy |
| `zbx-proxy -> srv1/srv2` | `10050/tcp` | passive agent checks |
| рабочая станция -> `zbx-server` | `80/tcp`, `443/tcp` | Zabbix frontend |

Если SNMP polling не работает, сначала проверить `161/udp`.

Если traps не приходят, сначала проверить `162/udp`.

## Как проверять SNMP до Zabbix

С `zbx-proxy`:

```bash
ping -c 4 <IP_SNMP_EMUL>
nc -zvu <IP_SNMP_EMUL> 161
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <IP_SNMP_EMUL> 1.3.6.1.2.1.1
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <IP_SNMP_EMUL> 1.3.6.1.2.1.1.5.0
```

Если эти команды работают, можно создавать host/items в Zabbix.

Если эти команды не работают, сначала исправить сеть, firewall или SNMP credentials.

## Как проверять traps до Zabbix

На `zbx-proxy`:

```bash
systemctl status snmptrapd --no-pager
ss -lunp | grep ':162'
journalctl -u snmptrapd -n 50 --no-pager
```

На `snmp-emul`:

```bash
snmptrap -v 2c -c public <IP_ZBX_PROXY> '' 1.3.6.1.6.3.1.1.5.3
```

На `zbx-proxy`:

```bash
tail -n 20 /var/lib/zabbix/snmptraps/snmptraps.log
```

В файле должна появиться строка:

```text
... ZBXTRAP <IP_SNMP_EMUL> ...
```

Zabbix сопоставляет trap с host по IP после `ZBXTRAP`.

Если там неправильный IP, trap может не попасть в нужный host.

## Частые ошибки

### Неправильный source для SNMP

Host в Zabbix настроен через proxy, но SNMP разрешен только от server.

Исправление:

- разрешить `161/udp` от `<IP_ZBX_PROXY>`;
- выполнять `snmpwalk` с `zbx-proxy`.

### Неправильный IP interface в Zabbix

В UI у host `snmp-emul` указан учебный IP или IP другой ВМ.

Исправление:

```text
Data collection -> Hosts -> snmp-emul -> Interfaces -> SNMP -> IP address = <IP_SNMP_EMUL>
```

### Host не назначен на proxy

SNMP-запросы идут с server, а не с proxy.

Исправление:

```text
Monitored by proxy = proxy-lab-01
```

### Ошибка SNMPv3 credentials

Признаки:

- `snmpwalk` не возвращает данные;
- Zabbix item становится `Unsupported`;
- в ошибке есть authentication/privacy/security.

Проверить:

```text
Security name: zbxsnmp
Security level: authPriv
Authentication protocol: SHA
Authentication passphrase: AuthPass123!
Privacy protocol: AES
Privacy passphrase: PrivPass123!
```

### MIB name не резолвится

Команда с `IF-MIB::ifDescr` не работает, но numeric OID работает.

Исправление:

- использовать numeric OID;
- проверить наличие MIB-файлов в `/usr/share/snmp/mibs`.

### Counter32 переполняется

На быстрых интерфейсах 32-bit counters могут быстро переполняться.

Лучше использовать:

```text
ifHCInOctets:  1.3.6.1.2.1.31.1.1.1.6
ifHCOutOctets: 1.3.6.1.2.1.31.1.1.1.10
```

### Trap пришел в файл, но не появился в Zabbix

Проверить:

- `StartSNMPTrapper=1`;
- `SNMPTrapperFile` совпадает с файлом, куда пишет handler;
- host `snmp-emul` существует;
- SNMP interface IP у host совпадает с IP после `ZBXTRAP`;
- item типа `SNMP trap` создан;
- host назначен на тот же proxy.

## Минимальный порядок настройки SNMP host в Zabbix

1. С `zbx-proxy` проверить `snmpwalk`.
2. В Zabbix создать host `snmp-emul`.
3. Указать `Monitored by proxy = proxy-lab-01`.
4. Добавить SNMP interface с IP `<IP_SNMP_EMUL>`.
5. Заполнить SNMPv3 credentials.
6. Создать первый простой item `sysName.0`.
7. Проверить `Latest data`.
8. Добавить остальные items.
9. Добавить LLD rule.
10. Проверить discovered items.

## Где это используется в лабораторных

| Файл | Что делает |
| --- | --- |
| `labs/03-1-snmpv3-lld/README.md` | SNMPv3 polling, items, LLD |
| `labs/03-2-trap-pipeline/README.md` | SNMP traps и trap items |
| `common/mib_reference.md` | Numeric OID и vendor MIB |
| `common/stand_settings.md` | Где менять IP и параметры стенда |
| `common/credentials.md` | SNMPv3 credentials и trap community |
