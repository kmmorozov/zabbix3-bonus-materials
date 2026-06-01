# Лабораторная 03-1. Полный SNMPv3-сценарий и LLD

## Цель

Настроить SNMPv3-мониторинг эмулятора `snmp-emul`, проверить OID вне Zabbix, создать SNMP host, базовые SNMP items и discovery rules для интерфейсов.

## Что должно получиться

В конце работы:

- `snmp-emul` отвечает на SNMPv3-запросы;
- в Zabbix создан host `snmp-emul`;
- заполнены все поля SNMPv3 interface;
- созданы базовые items `sysName`, `sysDescr`, `sysUpTime`;
- создана LLD rule для интерфейсов;
- созданы item prototypes для трафика, ошибок и operational status;
- настроены фильтры, чтобы не создавать лишние интерфейсы;
- все проверки CLI и UI зафиксированы.

## Исходные данные

- SNMP device IP: `192.168.56.40`
- Zabbix Proxy: `proxy-lab-01`
- SNMP port: `161/udp`
- SNMP version: `SNMPv3`
- Security name: `zbxsnmp`
- Security level: `authPriv`
- Authentication protocol: `SHA`
- Authentication passphrase: `AuthPass123!`
- Privacy protocol: `AES`
- Privacy passphrase: `PrivPass123!`

## Перед началом: где выполнять шаги

Замените IP `snmp-emul` на адрес вашего SNMP-эмулятора. Все CLI-проверки SNMP выполняются с `zbx-proxy`, потому что именно proxy будет опрашивать SNMP host в Zabbix.

Карта выполнения:

- шаги 1-6 выполнять на `zbx-proxy`;
- шаги 7-14 выполнять в Zabbix UI через frontend `zbx-server`;
- шаг 15 выполнять на `zbx-proxy`;
- шаги 16-26 выполнять в Zabbix UI;
- часть 11 про VLAN LLD выполнять в Zabbix UI и сверять через `snmpwalk` на `zbx-proxy`, если в эмуляторе есть VLAN OID;
- итоговый отчет заполнить после проверки Latest data и discovery.

Где менять IP:

- в командах `snmpwalk` и `snmpget` заменить `192.168.56.40` на IP вашего `snmp-emul`;
- в UI host `snmp-emul` заменить поле `SNMP interface -> IP address` на IP вашего `snmp-emul`;
- если proxy называется иначе, заменить `proxy-lab-01` в поле `Monitored by proxy`;
- в `files/snmpv3_commands.md` заменить `192.168.56.40` или выполнять команды с уже исправленным адресом.

## Часть 1. Что такое OID и MIB в этой лабораторной

Подробный общий справочник по стандартным MIB, учебному стенду и часто встречающимся вендорам находится здесь:

```text
lab_repo/common/mib_reference.md
```

### OID

OID, Object Identifier, это числовой путь к объекту в SNMP-дереве.

Пример:

```text
1.3.6.1.2.1.1.5.0
```

Этот OID означает:

- `1` - ISO;
- `1.3` - identified-organization;
- `1.3.6` - dod;
- `1.3.6.1` - internet;
- `1.3.6.1.2` - mgmt;
- `1.3.6.1.2.1` - mib-2;
- `1.3.6.1.2.1.1` - system;
- `1.3.6.1.2.1.1.5` - sysName;
- `.0` - scalar instance.

### MIB

MIB, Management Information Base, это описание объектов: имена, типы данных, смысл и структура OID.

Для базовых проверок используются стандартные MIB:

- `SNMPv2-MIB` - system objects: `sysDescr`, `sysObjectID`, `sysUpTime`, `sysContact`, `sysName`, `sysLocation`.
- `IF-MIB` - interface table: `ifDescr`, `ifType`, `ifMtu`, `ifSpeed`, `ifPhysAddress`, `ifAdminStatus`, `ifOperStatus`, `ifInOctets`, `ifOutOctets`, `ifInErrors`, `ifOutErrors`.
- `IF-MIB` high capacity counters: `ifHCInOctets`, `ifHCOutOctets`.

### Scalar OID и table OID

Scalar OID всегда заканчивается на `.0`.

Пример:

```text
sysName.0 = 1.3.6.1.2.1.1.5.0
```

Table OID содержит индекс строки.

Пример:

```text
ifDescr.2 = 1.3.6.1.2.1.2.2.1.2.2
```

Здесь последний `.2` означает interface index `2`.

## Часть 2. Таблица OID для лабораторной

| Назначение | MIB name | Numeric OID | Тип | Пример результата |
| --- | --- | --- | --- | --- |
| Описание устройства | `SNMPv2-MIB::sysDescr.0` | `1.3.6.1.2.1.1.1.0` | Text | `Linux snmp-emul...` |
| Object ID устройства | `SNMPv2-MIB::sysObjectID.0` | `1.3.6.1.2.1.1.2.0` | OID | `NET-SNMP-MIB::netSnmpAgentOIDs.10` |
| Uptime SNMP agent | `DISMAN-EVENT-MIB::sysUpTimeInstance` | `1.3.6.1.2.1.1.3.0` | TimeTicks | `1 day, 2:03:04` |
| Contact | `SNMPv2-MIB::sysContact.0` | `1.3.6.1.2.1.1.4.0` | Text | `admin@example.local` |
| Device name | `SNMPv2-MIB::sysName.0` | `1.3.6.1.2.1.1.5.0` | Text | `snmp-emul.lab.local` |
| Location | `SNMPv2-MIB::sysLocation.0` | `1.3.6.1.2.1.1.6.0` | Text | `Lab room` |
| Interface description | `IF-MIB::ifDescr` | `1.3.6.1.2.1.2.2.1.2` | Table/Text | `lo`, `ens160` |
| Interface type | `IF-MIB::ifType` | `1.3.6.1.2.1.2.2.1.3` | Table/Integer | `ethernetCsmacd(6)` |
| Interface admin status | `IF-MIB::ifAdminStatus` | `1.3.6.1.2.1.2.2.1.7` | Table/Integer | `up(1)` |
| Interface oper status | `IF-MIB::ifOperStatus` | `1.3.6.1.2.1.2.2.1.8` | Table/Integer | `up(1)` |
| Incoming octets 32-bit | `IF-MIB::ifInOctets` | `1.3.6.1.2.1.2.2.1.10` | Table/Counter32 | `123456` |
| Outgoing octets 32-bit | `IF-MIB::ifOutOctets` | `1.3.6.1.2.1.2.2.1.16` | Table/Counter32 | `123456` |
| Incoming errors | `IF-MIB::ifInErrors` | `1.3.6.1.2.1.2.2.1.14` | Table/Counter32 | `0` |
| Outgoing errors | `IF-MIB::ifOutErrors` | `1.3.6.1.2.1.2.2.1.20` | Table/Counter32 | `0` |
| Incoming octets 64-bit | `IF-MIB::ifHCInOctets` | `1.3.6.1.2.1.31.1.1.1.6` | Table/Counter64 | `123456789` |
| Outgoing octets 64-bit | `IF-MIB::ifHCOutOctets` | `1.3.6.1.2.1.31.1.1.1.10` | Table/Counter64 | `123456789` |
| Interface name | `IF-MIB::ifName` | `1.3.6.1.2.1.31.1.1.1.1` | Table/Text | `lo`, `ens160` |
| Interface alias | `IF-MIB::ifAlias` | `1.3.6.1.2.1.31.1.1.1.18` | Table/Text | `uplink`, empty |

## Часть 3. Проверка SNMPv3 вне Zabbix

### Шаг 1. Проверить доступность `snmp-emul`

**Зачем это делаем:** проверяем базовую IP-доступность SNMP-эмулятора до настройки SNMP credentials и Zabbix items.


Выполнить на `zbx-proxy`:

```bash
ping -c 4 192.168.56.40
nc -zvu 192.168.56.40 161
```

Ожидаемый результат:

- ping проходит;
- UDP-проверка может не дать надежного результата, но не должна показывать явную сетевую ошибку.

### Шаг 2. Проверить SNMP system tree

**Зачем это делаем:** проверяем стандартную system-ветку SNMP, чтобы подтвердить корректность SNMPv3 authPriv и увидеть идентичность устройства.


Выполнить на `zbx-proxy`:

```bash
snmpwalk -v3 -l authPriv \
  -u zbxsnmp \
  -a SHA -A 'AuthPass123!' \
  -x AES -X 'PrivPass123!' \
  192.168.56.40 \
  1.3.6.1.2.1.1
```

Что означает команда:

- `-v3`: использовать SNMPv3;
- `-l authPriv`: security level с аутентификацией и шифрованием;
- `-u zbxsnmp`: security name;
- `-a SHA`: auth protocol;
- `-A 'AuthPass123!'`: auth passphrase;
- `-x AES`: privacy protocol;
- `-X 'PrivPass123!'`: privacy passphrase;
- `192.168.56.40`: IP SNMP agent;
- `1.3.6.1.2.1.1`: system subtree.

Ожидаемый результат:

```text
SNMPv2-MIB::sysDescr.0 = STRING: Linux snmp-emul...
SNMPv2-MIB::sysObjectID.0 = OID: NET-SNMP-MIB::netSnmpAgentOIDs.10
DISMAN-EVENT-MIB::sysUpTimeInstance = Timeticks: ...
SNMPv2-MIB::sysContact.0 = STRING: ...
SNMPv2-MIB::sysName.0 = STRING: snmp-emul.lab.local
SNMPv2-MIB::sysLocation.0 = STRING: ...
```

Если ошибка `Authentication failure`:

- проверить username;
- проверить auth protocol;
- проверить auth passphrase;
- проверить privacy protocol;
- проверить privacy passphrase.

Если ошибка `Timeout`:

- проверить firewall на `snmp-emul`;
- проверить `systemctl status snmpd`;
- проверить IP;
- проверить маршрут.

### Шаг 3. Проверить конкретные scalar OID

**Зачем это делаем:** проверяем отдельные scalar OID, которые затем будут заведены как конкретные Zabbix items.


Выполнить на `zbx-proxy`:

```bash
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.1.5.0
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.1.1.0
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.1.3.0
```

Ожидаемый результат:

- `sysName.0` возвращает имя;
- `sysDescr.0` возвращает описание;
- `sysUpTime.0` возвращает TimeTicks.

### Шаг 4. Проверить MIB name через `snmptranslate`

**Зачем это делаем:** связываем человекочитаемые MIB-имена с numeric OID и изучаем типы/enum перед созданием item.


Выполнить на `zbx-proxy`:

```bash
snmptranslate -On SNMPv2-MIB::sysName.0
snmptranslate -On SNMPv2-MIB::sysDescr.0
snmptranslate -On IF-MIB::ifDescr
snmptranslate -On IF-MIB::ifHCInOctets
snmptranslate -Td IF-MIB::ifOperStatus
```

Ожидаемый результат:

```text
.1.3.6.1.2.1.1.5.0
.1.3.6.1.2.1.1.1.0
.1.3.6.1.2.1.2.2.1.2
.1.3.6.1.2.1.31.1.1.1.6
```

`snmptranslate -Td IF-MIB::ifOperStatus` покажет описание объекта, тип и enum-значения.

Важные enum для `ifOperStatus`:

- `1`: up
- `2`: down
- `3`: testing
- `4`: unknown
- `5`: dormant
- `6`: notPresent
- `7`: lowerLayerDown

## Часть 4. Проверка interface table

### Шаг 5. Получить список интерфейсов

**Зачем это делаем:** получаем IF-MIB индексы интерфейсов; эти индексы станут {#SNMPINDEX} в LLD.


Выполнить на `zbx-proxy`:

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 IF-MIB::ifDescr
```

Если MIB names не работают, использовать numeric OID:

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.2.2.1.2
```

Пример:

```text
IF-MIB::ifDescr.1 = STRING: lo
IF-MIB::ifDescr.2 = STRING: ens160
```

Здесь:

- `1` - `{#SNMPINDEX}` для `lo`;
- `2` - `{#SNMPINDEX}` для `ens160`.

### Шаг 6. Проверить counters и status по конкретному индексу

**Зачем это делаем:** проверяем конкретный интерфейс и его counters/status до создания prototypes, чтобы убедиться в наличии нужных OID.


Если рабочий интерфейс имеет index `2`, выполнить:

```bash
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 IF-MIB::ifOperStatus.2
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 IF-MIB::ifHCInOctets.2
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 IF-MIB::ifHCOutOctets.2
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 IF-MIB::ifInErrors.2
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 IF-MIB::ifOutErrors.2
```

Ожидаемый результат:

- `ifOperStatus.2` возвращает `up(1)` или число `1`;
- counters возвращают числа;
- errors обычно `0`.

## Часть 5. Создание SNMP host в Zabbix UI

### Шаг 7. Открыть создание host

**Зачем это делаем:** создаем карточку monitored device в Zabbix, к которой будут привязаны SNMP interface, items и discovery rules.


В UI перейти:

```text
Data collection -> Hosts
```

Нажать:

```text
Create host
```

### Шаг 8. Заполнить вкладку Host

**Зачем это делаем:** заполняем основные поля host и SNMP interface, чтобы Zabbix знал IP, порт и proxy для опроса устройства.


Поля:

- `Host name`: `snmp-emul`
- `Visible name`: `snmp-emul`
- `Groups`: создать или выбрать `Network emulators`
- `Monitored by proxy`: `proxy-lab-01`

Interface:

- нажать `Add`;
- `Type`: `SNMP`;
- `IP address`: `192.168.56.40`;
- `DNS name`: оставить пустым;
- `Connect to`: `IP`;
- `Port`: `161`;
- `Default`: включено.

### Шаг 9. Заполнить SNMPv3 fields

**Зачем это делаем:** задаем SNMPv3 security параметры, без которых Zabbix не сможет выполнить authPriv polling.


В interface или host settings заполнить SNMP details.

Поля:

- `SNMP version`: `SNMPv3`
- `Context name`: оставить пустым
- `Security name`: `zbxsnmp`
- `Security level`: `authPriv`
- `Authentication protocol`: `SHA`
- `Authentication passphrase`: `AuthPass123!`
- `Privacy protocol`: `AES`
- `Privacy passphrase`: `PrivPass123!`

Если в вашей версии Zabbix SNMPv3 credentials задаются на item, тогда в host interface задается только SNMP interface, а security fields заполняются в каждом SNMP item. В этой лабораторной используйте те же значения.

Пояснение:

- `Context name` нужен для SNMP contexts. В учебном эмуляторе не используется.
- `Security name` должен совпадать с SNMPv3 user.
- `authPriv` означает authentication + privacy.
- `SHA` проверяет подлинность.
- `AES` шифрует payload.

Нажать:

```text
Add
```

## Часть 6. Создание базовых SNMP items

### Шаг 10. Создать item `SNMP System Name`

**Зачем это делаем:** создаем первый простой SNMP item для проверки, что Zabbix получает имя устройства по OID sysName.0.


Открыть:

```text
Data collection -> Hosts -> snmp-emul -> Items -> Create item
```

Заполнить поля:

- `Name`: `SNMP System Name`
- `Type`: `SNMP agent`
- `Key`: `snmp.sysName`
- `Host interface`: `192.168.56.40:161`
- `SNMP OID`: `1.3.6.1.2.1.1.5.0`
- `Type of information`: `Text`
- `Update interval`: `60s`
- `History storage period`: `7d`
- `Trends storage period`: оставить пустым, для text не используется
- `Applications` или `Tags`: если есть tags, добавить:
  - `component`: `snmp`
  - `oid`: `sysName`

Нажать:

```text
Add
```

### Шаг 11. Создать item `SNMP System Description`

**Зачем это делаем:** создаем item с описанием устройства, чтобы видеть sysDescr и подтверждать тип SNMP agent.


Поля:

- `Name`: `SNMP System Description`
- `Type`: `SNMP agent`
- `Key`: `snmp.sysDescr`
- `Host interface`: `192.168.56.40:161`
- `SNMP OID`: `1.3.6.1.2.1.1.1.0`
- `Type of information`: `Text`
- `Update interval`: `60s`
- tag `component`: `snmp`
- tag `oid`: `sysDescr`

### Шаг 12. Создать item `SNMP System Uptime`

**Зачем это делаем:** создаем numeric item для uptime, чтобы проверить не только текстовые, но и числовые SNMP-значения.


Поля:

- `Name`: `SNMP System Uptime`
- `Type`: `SNMP agent`
- `Key`: `snmp.sysUpTime`
- `Host interface`: `192.168.56.40:161`
- `SNMP OID`: `1.3.6.1.2.1.1.3.0`
- `Type of information`: `Numeric unsigned`
- `Units`: `uptime`
- `Update interval`: `60s`
- `History storage period`: `7d`
- `Trends storage period`: `30d`
- tag `component`: `snmp`
- tag `oid`: `sysUpTime`

Если Zabbix показывает TimeTicks не как секунды, оставьте `Units` пустым и зафиксируйте исходное значение. Для учебной цели важнее проверить SNMP path.

### Шаг 13. Проверить Latest data

**Зачем это делаем:** проверяем, что базовые SNMP items реально собираются через proxy и отображаются в frontend без состояния `Unsupported`.


Открыть:

```text
Monitoring -> Latest data
```

Фильтр:

- `Hosts`: `snmp-emul`
- `Name`: `SNMP`
- нажать `Apply`

Ожидаемый результат:

- item `SNMP System Name` имеет текстовое значение;
- item `SNMP System Description` имеет текстовое значение;
- item `SNMP System Uptime` получает numeric значение;
- `Last check` обновляется;
- нет статуса `Unsupported`.

Если item unsupported:

- открыть item;
- проверить SNMP OID;
- проверить SNMPv3 credentials;
- выполнить тот же OID через `snmpget` с `zbx-proxy`;
- проверить, что host monitored by proxy `proxy-lab-01`.

## Часть 7. Создание LLD rule для интерфейсов

### Шаг 14. Создать discovery rule

**Зачем это делаем:** создаем LLD rule, которая автоматически найдет интерфейсы и сформирует макросы для prototypes.


Открыть:

```text
Data collection -> Hosts -> snmp-emul -> Discovery rules -> Create discovery rule
```

Заполнить поля:

- `Name`: `Network interfaces discovery`
- `Type`: `SNMP agent`
- `Key`: `net.if.discovery`
- `Host interface`: `192.168.56.40:161`
- `SNMP OID`: `discovery[{#IFDESCR},1.3.6.1.2.1.2.2.1.2,{#IFNAME},1.3.6.1.2.1.31.1.1.1.1,{#IFALIAS},1.3.6.1.2.1.31.1.1.1.18,{#IFOPERSTATUS},1.3.6.1.2.1.2.2.1.8]`
- `Update interval`: `1h`
- `Keep lost resources period`: `7d`
- `Enabled`: yes

Пояснение OID в discovery:

- `{#IFDESCR}` из `ifDescr`: человекочитаемое описание интерфейса;
- `{#IFNAME}` из `ifName`: короткое имя интерфейса;
- `{#IFALIAS}` из `ifAlias`: alias/description, если есть;
- `{#IFOPERSTATUS}` из `ifOperStatus`: текущее operational state.

Нажать:

```text
Add
```

### Шаг 15. Проверить результат discovery вручную

**Зачем это делаем:** сверяем результат LLD с прямым snmpwalk, чтобы понимать, какие индексы и значения Zabbix должен обнаружить.


Выполнить на `zbx-proxy`:

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.2.2.1.2
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.31.1.1.1.1
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.2.2.1.8
```

Сопоставить индексы:

```text
ifDescr.1 = lo
ifName.1 = lo
ifOperStatus.1 = up(1)

ifDescr.2 = ens160
ifName.2 = ens160
ifOperStatus.2 = up(1)
```

### Шаг 16. Добавить фильтр discovery

**Зачем это делаем:** ограничиваем discovery полезными интерфейсами, чтобы не создавать items для loopback, docker, veth и других шумных сущностей.


Открыть discovery rule:

```text
Network interfaces discovery -> Filters
```

Добавить условия:

Condition 1:

- `Macro`: `{#IFNAME}`
- `Operator`: `does not match`
- `Regular expression`: `^(lo|null|docker.*|veth.*|virbr.*)$`

Condition 2:

- `Macro`: `{#IFOPERSTATUS}`
- `Operator`: `matches`
- `Regular expression`: `^(1|up)$`

Если значение `{#IFOPERSTATUS}` приходит как `up(1)`, используйте:

```text
^(1|up|up\(1\))$
```

Formula:

```text
A and B
```

Сохранить.

## Часть 8. Создание item prototypes

### Шаг 17. Prototype для incoming traffic

**Зачем это делаем:** создаем prototype входящего трафика на основе 64-bit counter и преобразуем octets/sec в bits/sec.


Открыть:

```text
Discovery rules -> Network interfaces discovery -> Item prototypes -> Create item prototype
```

Поля:

- `Name`: `Interface {#IFNAME}: Incoming traffic`
- `Type`: `SNMP agent`
- `Key`: `net.if.in[{#SNMPINDEX}]`
- `Host interface`: `192.168.56.40:161`
- `SNMP OID`: `1.3.6.1.2.1.31.1.1.1.6.{#SNMPINDEX}`
- `Type of information`: `Numeric unsigned`
- `Units`: `bps`
- `Update interval`: `60s`
- `History storage period`: `7d`
- `Trends storage period`: `30d`

Preprocessing:

1. `Change per second`
2. `Custom multiplier`: `8`

Пояснение:

- `ifHCInOctets` считает octets;
- `Change per second` превращает counter в octets/sec;
- multiplier `8` превращает octets/sec в bits/sec.

Tags:

- `component`: `interface`
- `direction`: `in`
- `ifname`: `{#IFNAME}`

### Шаг 18. Prototype для outgoing traffic

**Зачем это делаем:** создаем prototype исходящего трафика, чтобы мониторить обе стороны интерфейсной нагрузки.


Поля:

- `Name`: `Interface {#IFNAME}: Outgoing traffic`
- `Type`: `SNMP agent`
- `Key`: `net.if.out[{#SNMPINDEX}]`
- `SNMP OID`: `1.3.6.1.2.1.31.1.1.1.10.{#SNMPINDEX}`
- `Type of information`: `Numeric unsigned`
- `Units`: `bps`
- `Update interval`: `60s`

Preprocessing:

1. `Change per second`
2. `Custom multiplier`: `8`

Tags:

- `component`: `interface`
- `direction`: `out`
- `ifname`: `{#IFNAME}`

### Шаг 19. Prototype для input errors

**Зачем это делаем:** создаем событие для роста входящих ошибок, чтобы показать связь SNMP counters, preprocessing и trigger logic.


Поля:

- `Name`: `Interface {#IFNAME}: Input errors`
- `Type`: `SNMP agent`
- `Key`: `net.if.in.errors[{#SNMPINDEX}]`
- `SNMP OID`: `1.3.6.1.2.1.2.2.1.14.{#SNMPINDEX}`
- `Type of information`: `Numeric unsigned`
- `Units`: `errors/s`
- `Update interval`: `60s`

Preprocessing:

1. `Change per second`

Tags:

- `component`: `interface`
- `error`: `in`
- `ifname`: `{#IFNAME}`

### Шаг 20. Prototype для output errors

**Зачем это делаем:** создаем событие для роста исходящих ошибок, чтобы контролировать проблемы передачи на обнаруженном интерфейсе.


Поля:

- `Name`: `Interface {#IFNAME}: Output errors`
- `Type`: `SNMP agent`
- `Key`: `net.if.out.errors[{#SNMPINDEX}]`
- `SNMP OID`: `1.3.6.1.2.1.2.2.1.20.{#SNMPINDEX}`
- `Type of information`: `Numeric unsigned`
- `Units`: `errors/s`
- `Update interval`: `60s`

Preprocessing:

1. `Change per second`

Tags:

- `component`: `interface`
- `error`: `out`
- `ifname`: `{#IFNAME}`

### Шаг 21. Prototype для operational status

**Зачем это делаем:** создаем status prototype, который превращает ifOperStatus в контролируемое состояние интерфейса.


Поля:

- `Name`: `Interface {#IFNAME}: Operational status`
- `Type`: `SNMP agent`
- `Key`: `net.if.status[{#SNMPINDEX}]`
- `SNMP OID`: `1.3.6.1.2.1.2.2.1.8.{#SNMPINDEX}`
- `Type of information`: `Numeric unsigned`
- `Update interval`: `60s`

Value mapping:

- если доступен стандартный mapping interface status, выбрать его;
- если нет, создать mapping:
  - `1`: `up`
  - `2`: `down`
  - `3`: `testing`
  - `4`: `unknown`
  - `5`: `dormant`
  - `6`: `notPresent`
  - `7`: `lowerLayerDown`

Tags:

- `component`: `interface`
- `ifname`: `{#IFNAME}`

## Часть 9. Trigger prototypes

### Шаг 22. Trigger для interface down

**Зачем это делаем:** создаем событие при down-состоянии интерфейса на основе обнаруженного индекса.


Открыть:

```text
Discovery rules -> Network interfaces discovery -> Trigger prototypes -> Create trigger prototype
```

Поля:

- `Name`: `Interface {#IFNAME} is down`
- `Severity`: `Average`
- `Expression`: выбрать item `Interface {#IFNAME}: Operational status`

Expression:

```text
last(/snmp-emul/net.if.status[{#SNMPINDEX}])=2
```

Tags:

- `component`: `interface`
- `event`: `link_down`
- `ifname`: `{#IFNAME}`

### Шаг 23. Trigger для high input errors

**Зачем это делаем:** создаем trigger prototype для роста входящих ошибок, чтобы Zabbix автоматически создавал события по каждому обнаруженному интерфейсу.


Поля:

- `Name`: `Interface {#IFNAME}: high input errors`
- `Severity`: `Warning`
- `Expression`:

```text
min(/snmp-emul/net.if.in.errors[{#SNMPINDEX}],5m)>0
```

### Шаг 24. Trigger для high output errors

**Зачем это делаем:** создаем trigger prototype для роста исходящих ошибок, чтобы контролировать проблемы передачи на каждом обнаруженном интерфейсе.


Поля:

- `Name`: `Interface {#IFNAME}: high output errors`
- `Severity`: `Warning`
- `Expression`:

```text
min(/snmp-emul/net.if.out.errors[{#SNMPINDEX}],5m)>0
```

## Часть 10. Запуск и проверка discovery

### Шаг 25. Запустить discovery сейчас

**Зачем это делаем:** форсируем LLD, чтобы не ждать планового интервала и сразу проверить созданные prototypes.


В UI открыть:

```text
Data collection -> Hosts -> snmp-emul -> Discovery rules
```

На rule `Network interfaces discovery` нажать:

```text
Execute now
```

Подождать 1-2 минуты.

Открыть:

```text
Data collection -> Hosts -> snmp-emul -> Items
```

Фильтр:

- `Name`: `Interface`
- нажать `Apply`

Ожидаемый результат:

- появились discovered item;
- нет item для `lo`, если фильтр исключил loopback;
- есть item для рабочего интерфейса.

### Шаг 26. Проверить Latest data

**Зачем это делаем:** проверяем, что discovered items начали собирать реальные значения и что фильтры LLD не создали лишний шум.


Открыть:

```text
Monitoring -> Latest data
```

Фильтр:

- `Host`: `snmp-emul`
- `Name`: `Interface`

Ожидаемый результат:

- traffic counters обновляются;
- operational status имеет значение `up`;
- errors равны `0` или небольшим значениям;
- item не unsupported.

## Часть 11. VLAN LLD

На стандартном Linux `snmpd` VLAN table может отсутствовать. Поэтому в этой лабораторной VLAN LLD выполняется как проектное упражнение, если в эмуляторе есть соответствующие OID.

Если VLAN OID доступны, используйте:

- VLAN ID macro: `{#VLANID}`
- VLAN name macro: `{#VLANNAME}`

Пример discovery OID для учебного эмулятора:

```text
discovery[{#VLANID},1.3.6.1.4.1.8072.9999.10.1.1,{#VLANNAME},1.3.6.1.4.1.8072.9999.10.1.2]
```

Если таких OID нет, зафиксируйте:

```text
VLAN LLD не выполнялась, так как стандартный Linux Net-SNMP эмулятор не отдает VLAN table.
Для production-сценария нужна реальная MIB конкретного вендора или расширенный эмулятор.
```

## Часть 12. Итоговый отчет

Заполнить:

```text
SNMP device IP:
SNMP version:
Security name:
Security level:
Auth protocol:
Privacy protocol:
Проверенные system OID:
Проверенные IF-MIB OID:
Созданные SNMP items:
Созданная LLD rule:
Созданные item prototypes:
Созданные trigger prototypes:
Какие интерфейсы исключены фильтром:
Unsupported items:
Итоговый вывод:
```

Пример вывода:

```text
SNMPv3 host snmp-emul создан.
Credentials authPriv проверены через snmpwalk.
OID sysName/sysDescr/sysUpTime собираются.
LLD по IF-MIB создает item prototypes для рабочего интерфейса.
Loopback исключен фильтром.
Latest data обновляется, unsupported items нет.
```
