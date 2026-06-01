# Справочник по MIB и OID для стенда и типовых вендоров

Этот справочник нужен для лабораторных работ по SNMP polling, LLD и trap pipeline.

Он не является рыночным рейтингом производителей. Раздел "10 вендоров" - это практический список производителей, которые часто встречаются в Zabbix/SNMP-мониторинге сетевого, security и инженерного оборудования.

## 1. Базовые понятия

### OID

OID, Object Identifier, это числовой путь к объекту в SNMP-дереве.

Пример:

```text
1.3.6.1.2.1.1.5.0
```

Это `SNMPv2-MIB::sysName.0`, имя устройства.

### MIB

MIB, Management Information Base, это текстовое описание SNMP-объектов:

- имя объекта;
- числовой OID;
- тип данных;
- права доступа;
- описание;
- таблицы и индексы;
- enum-значения.

### Scalar и table OID

Scalar OID заканчивается на `.0`.

Пример:

```text
SNMPv2-MIB::sysName.0
1.3.6.1.2.1.1.5.0
```

Table OID заканчивается индексом строки.

Пример:

```text
IF-MIB::ifDescr.2
1.3.6.1.2.1.2.2.1.2.2
```

Здесь последний `.2` - индекс интерфейса.

## 2. Как определить вендора устройства

Первый OID, который нужно получить с любого SNMP-устройства:

```text
SNMPv2-MIB::sysObjectID.0
1.3.6.1.2.1.1.2.0
```

Команда:

```bash
snmpget -v3 -l authPriv \
  -u zbxsnmp \
  -a SHA -A 'AuthPass123!' \
  -x AES -X 'PrivPass123!' \
  192.168.56.40 \
  1.3.6.1.2.1.1.2.0
```

Пример ответа:

```text
SNMPv2-MIB::sysObjectID.0 = OID: NET-SNMP-MIB::netSnmpAgentOIDs.10
```

Если ответ числовой:

```text
1.3.6.1.4.1.8072.3.2.10
```

Ветка `1.3.6.1.4.1` означает private enterprise. Следующее число после нее - enterprise number производителя.

Пример:

```text
1.3.6.1.4.1.8072
```

`8072` - Net-SNMP.

## 3. Команды для работы с MIB

Показать числовой OID по имени:

```bash
snmptranslate -On SNMPv2-MIB::sysName.0
snmptranslate -On IF-MIB::ifDescr
snmptranslate -On IF-MIB::ifHCInOctets
```

Показать описание объекта из MIB:

```bash
snmptranslate -Td IF-MIB::ifOperStatus
```

Показать дерево:

```bash
snmptranslate -Tp IF-MIB::interfaces
```

Если MIB names не резолвятся, используйте numeric OID. Для лабораторных работ numeric OID достаточно.

## 4. Где обычно лежат MIB в Linux

Типовые каталоги Net-SNMP:

```text
/usr/share/snmp/mibs
/usr/share/snmp/mibs/iana
/usr/share/snmp/mibs/ietf
```

Проверить:

```bash
ls -l /usr/share/snmp/mibs
```

Если MIB-файлы добавлены вручную, можно указать путь:

```bash
export MIBDIRS=/usr/share/snmp/mibs:/opt/vendor-mibs
export MIBS=+ALL
```

Постоянно для пользователя:

```bash
mkdir -p ~/.snmp
cat > ~/.snmp/snmp.conf <<'EOF'
mibs +ALL
EOF
```

Важно: на некоторых Linux-дистрибутивах часть MIB отключена или не поставляется из-за лицензий. В таком случае используйте numeric OID.

## 5. Стандартные MIB для любого стенда

### SNMPv2-MIB

Используется для базовой идентификации устройства.

| Объект | OID | Назначение | Тип |
| --- | --- | --- | --- |
| `sysDescr.0` | `1.3.6.1.2.1.1.1.0` | Описание устройства/агента | Text |
| `sysObjectID.0` | `1.3.6.1.2.1.1.2.0` | Enterprise/model OID | OID |
| `sysUpTime.0` | `1.3.6.1.2.1.1.3.0` | Uptime SNMP agent | TimeTicks |
| `sysContact.0` | `1.3.6.1.2.1.1.4.0` | Контакт администратора | Text |
| `sysName.0` | `1.3.6.1.2.1.1.5.0` | Имя устройства | Text |
| `sysLocation.0` | `1.3.6.1.2.1.1.6.0` | Локация | Text |

Проверка:

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> 1.3.6.1.2.1.1
```

### IF-MIB

Используется для интерфейсов.

| Объект | OID | Назначение | Тип |
| --- | --- | --- | --- |
| `ifDescr` | `1.3.6.1.2.1.2.2.1.2` | Описание интерфейса | Text table |
| `ifType` | `1.3.6.1.2.1.2.2.1.3` | Тип интерфейса | Integer enum |
| `ifMtu` | `1.3.6.1.2.1.2.2.1.4` | MTU | Integer |
| `ifSpeed` | `1.3.6.1.2.1.2.2.1.5` | Скорость, Counter32/ Gauge | Gauge |
| `ifAdminStatus` | `1.3.6.1.2.1.2.2.1.7` | Administrative status | Integer enum |
| `ifOperStatus` | `1.3.6.1.2.1.2.2.1.8` | Operational status | Integer enum |
| `ifInOctets` | `1.3.6.1.2.1.2.2.1.10` | Входящие octets, 32-bit | Counter32 |
| `ifInErrors` | `1.3.6.1.2.1.2.2.1.14` | Входящие ошибки | Counter32 |
| `ifOutOctets` | `1.3.6.1.2.1.2.2.1.16` | Исходящие octets, 32-bit | Counter32 |
| `ifOutErrors` | `1.3.6.1.2.1.2.2.1.20` | Исходящие ошибки | Counter32 |
| `ifName` | `1.3.6.1.2.1.31.1.1.1.1` | Короткое имя интерфейса | Text table |
| `ifHCInOctets` | `1.3.6.1.2.1.31.1.1.1.6` | Входящие octets, 64-bit | Counter64 |
| `ifHCOutOctets` | `1.3.6.1.2.1.31.1.1.1.10` | Исходящие octets, 64-bit | Counter64 |
| `ifAlias` | `1.3.6.1.2.1.31.1.1.1.18` | Alias/description интерфейса | Text table |

Первый walk:

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> IF-MIB::ifDescr
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> IF-MIB::ifOperStatus
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> IF-MIB::ifHCInOctets
```

Numeric:

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> 1.3.6.1.2.1.2.2.1.2
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> 1.3.6.1.2.1.2.2.1.8
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> 1.3.6.1.2.1.31.1.1.1.6
```

`ifOperStatus` enum:

- `1`: up
- `2`: down
- `3`: testing
- `4`: unknown
- `5`: dormant
- `6`: notPresent
- `7`: lowerLayerDown

### ENTITY-MIB

Используется для инвентаризации модулей, плат, блоков питания, вентиляторов, SFP.

| Объект | OID | Назначение |
| --- | --- | --- |
| `entPhysicalDescr` | `1.3.6.1.2.1.47.1.1.1.1.2` | Описание физического компонента |
| `entPhysicalVendorType` | `1.3.6.1.2.1.47.1.1.1.1.3` | Тип компонента |
| `entPhysicalName` | `1.3.6.1.2.1.47.1.1.1.1.7` | Имя компонента |
| `entPhysicalHardwareRev` | `1.3.6.1.2.1.47.1.1.1.1.8` | Hardware revision |
| `entPhysicalFirmwareRev` | `1.3.6.1.2.1.47.1.1.1.1.9` | Firmware revision |
| `entPhysicalSoftwareRev` | `1.3.6.1.2.1.47.1.1.1.1.10` | Software revision |
| `entPhysicalSerialNum` | `1.3.6.1.2.1.47.1.1.1.1.11` | Serial number |
| `entPhysicalModelName` | `1.3.6.1.2.1.47.1.1.1.1.13` | Model |

Проверка:

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> 1.3.6.1.2.1.47.1.1.1.1.2
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> 1.3.6.1.2.1.47.1.1.1.1.11
```

### ENTITY-SENSOR-MIB

Используется для sensor data: temperature, voltage, current, power.

| Объект | OID | Назначение |
| --- | --- | --- |
| `entPhySensorType` | `1.3.6.1.2.1.99.1.1.1.1` | Тип сенсора |
| `entPhySensorScale` | `1.3.6.1.2.1.99.1.1.1.2` | Scale |
| `entPhySensorPrecision` | `1.3.6.1.2.1.99.1.1.1.3` | Precision |
| `entPhySensorValue` | `1.3.6.1.2.1.99.1.1.1.4` | Значение |
| `entPhySensorOperStatus` | `1.3.6.1.2.1.99.1.1.1.5` | Status |

Проверка:

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' <ip> 1.3.6.1.2.1.99.1.1.1
```

### HOST-RESOURCES-MIB

Полезен для Linux/Windows/server-like устройств.

| Объект | OID | Назначение |
| --- | --- | --- |
| `hrSystemUptime` | `1.3.6.1.2.1.25.1.1.0` | Uptime ОС |
| `hrStorageDescr` | `1.3.6.1.2.1.25.2.3.1.3` | Storage name |
| `hrStorageAllocationUnits` | `1.3.6.1.2.1.25.2.3.1.4` | Block size |
| `hrStorageSize` | `1.3.6.1.2.1.25.2.3.1.5` | Storage size |
| `hrStorageUsed` | `1.3.6.1.2.1.25.2.3.1.6` | Storage used |
| `hrProcessorLoad` | `1.3.6.1.2.1.25.3.3.1.2` | CPU load per processor |

### LLDP-MIB

Полезен для топологии.

| Объект | OID | Назначение |
| --- | --- | --- |
| `lldpLocSysName` | `1.0.8802.1.1.2.1.3.3.0` | Local system name |
| `lldpRemSysName` | `1.0.8802.1.1.2.1.4.1.1.9` | Neighbor name |
| `lldpRemPortDesc` | `1.0.8802.1.1.2.1.4.1.1.8` | Neighbor port description |

### UPS-MIB

Стандартная MIB для UPS, если устройство ее поддерживает.

| Объект | OID | Назначение |
| --- | --- | --- |
| `upsIdentManufacturer` | `1.3.6.1.2.1.33.1.1.1.0` | Manufacturer |
| `upsIdentModel` | `1.3.6.1.2.1.33.1.1.2.0` | Model |
| `upsBatteryStatus` | `1.3.6.1.2.1.33.1.2.1.0` | Battery status |
| `upsSecondsOnBattery` | `1.3.6.1.2.1.33.1.2.2.0` | Seconds on battery |
| `upsEstimatedMinutesRemaining` | `1.3.6.1.2.1.33.1.2.3.0` | Runtime remaining |
| `upsEstimatedChargeRemaining` | `1.3.6.1.2.1.33.1.2.4.0` | Battery charge |
| `upsBatteryVoltage` | `1.3.6.1.2.1.33.1.2.5.0` | Battery voltage |
| `upsBatteryTemperature` | `1.3.6.1.2.1.33.1.2.7.0` | Battery temperature |
| `upsOutputLoad` | `1.3.6.1.2.1.33.1.4.4.1.5` | Output load table |

## 6. MIB/OID текущего учебного стенда

### `snmp-emul`

`snmp-emul` работает на Net-SNMP.

Private enterprise:

```text
Net-SNMP PEN: 8072
Base enterprise OID: 1.3.6.1.4.1.8072
```

Проверка:

```bash
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.1.2.0
```

Обязательные для лабораторной ветки:

- `SNMPv2-MIB::system`: `1.3.6.1.2.1.1`
- `IF-MIB::interfaces`: `1.3.6.1.2.1.2`
- `IF-MIB::ifXTable`: `1.3.6.1.2.1.31.1.1.1`
- `HOST-RESOURCES-MIB`: `1.3.6.1.2.1.25`

Учебная ветка для traps:

```text
1.3.6.1.4.1.8072.9999
```

Используемые trap OID:

| Событие | OID | Значение |
| --- | --- | --- |
| `linkDown` | `1.3.6.1.6.3.1.1.5.3` | Стандартный trap IF-MIB/SNMPv2 |
| `powerLost` | `1.3.6.1.4.1.8072.9999.1` | Учебная потеря питания |
| `tempHigh` | `1.3.6.1.4.1.8072.9999.2` | Учебная высокая температура |

## 7. Практический топ-10 вендоров для SNMP/Zabbix

### 1. Cisco

Enterprise:

```text
Cisco PEN: 9
Base OID: 1.3.6.1.4.1.9
```

Типовые MIB:

- `CISCO-PROCESS-MIB` - CPU;
- `CISCO-MEMORY-POOL-MIB` - memory pools;
- `CISCO-ENVMON-MIB` - temperature, fans, power supply;
- `CISCO-ENTITY-SENSOR-MIB` - sensors;
- `ENTITY-MIB` - inventory;
- `IF-MIB` - interfaces;
- `CISCO-CONFIG-MAN-MIB` - config changes.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.2.2.1.2
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.47.1.1.1.1.2
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.9
```

Частые метрики:

- interface traffic/errors/status;
- CPU 5 min;
- memory used/free;
- temperature;
- fan/power supply state;
- inventory serial/model;
- configuration change events.

### 2. Juniper

Enterprise:

```text
Juniper PEN: 2636
Base OID: 1.3.6.1.4.1.2636
```

Типовые MIB:

- `JUNIPER-MIB`;
- `JUNIPER-CHASSIS-DEFINES-MIB`;
- `JUNIPER-ALARM-MIB`;
- `JUNIPER-VIRTUALCHASSIS-MIB`;
- `IF-MIB`;
- `ENTITY-MIB`.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.2636
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.2.2.1.2
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.47
```

Частые метрики:

- interface traffic/errors/status;
- chassis alarms;
- routing engine CPU/memory;
- temperature;
- fan/power supply;
- FPC/PIC/MIC inventory.

### 3. Huawei

Enterprise:

```text
Huawei PEN: 2011
Base OID: 1.3.6.1.4.1.2011
```

Типовые MIB:

- `HUAWEI-MIB`;
- `HUAWEI-ENTITY-EXTENT-MIB`;
- `HUAWEI-CPU-MIB`;
- `HUAWEI-MEMORY-MIB`;
- `HUAWEI-IFM-MIB`;
- `IF-MIB`;
- `ENTITY-MIB`.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.2011
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.2.2.1.2
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.47
```

Частые метрики:

- interface traffic/errors/status;
- CPU;
- memory;
- board state;
- optical modules;
- alarms;
- power/fan/temperature.

### 4. HPE / Aruba

Enterprise:

```text
HPE/HP PEN: 11
Aruba PEN: 14823
HPE Base OID: 1.3.6.1.4.1.11
Aruba Base OID: 1.3.6.1.4.1.14823
```

Типовые MIB:

- `HP-ICF-*`;
- `ARUBA-*`;
- `WLSX-*`;
- `IF-MIB`;
- `ENTITY-MIB`;
- `LLDP-MIB`.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.11
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.14823
snmpwalk <snmp_options> <ip> 1.0.8802.1.1.2
```

Частые метрики:

- switch ports;
- PoE state and power;
- LLDP neighbors;
- wireless controller/AP metrics;
- CPU/memory;
- fan/power/temperature.

### 5. MikroTik

Enterprise:

```text
MikroTik PEN: 14988
Base OID: 1.3.6.1.4.1.14988
```

Типовые MIB:

- `MIKROTIK-MIB`;
- `IF-MIB`;
- `HOST-RESOURCES-MIB`;
- `IP-MIB`.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.14988
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.2.2.1.2
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.25
```

Частые метрики:

- interface traffic/errors/status;
- CPU load;
- memory;
- disk/storage;
- wireless registration table;
- temperature/voltage where supported.

Особенность MikroTik:

- на RouterOS удобно смотреть OID через CLI команду `/interface print oid`;
- для некоторых объектов проще использовать стандартные MIB, чем vendor MIB.

### 6. Ubiquiti

Enterprise:

```text
Ubiquiti PEN: 41112
Base OID: 1.3.6.1.4.1.41112
```

Типовые MIB:

- `UBNT-MIB`;
- `UBNT-UniFi-MIB`;
- `IF-MIB`;
- `HOST-RESOURCES-MIB`.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.41112
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.2.2.1.2
```

Частые метрики:

- interface traffic;
- radio/AP status;
- wireless client count;
- signal level;
- CPU/memory;
- device temperature where supported.

### 7. Fortinet

Enterprise:

```text
Fortinet PEN: 12356
Base OID: 1.3.6.1.4.1.12356
```

Типовые MIB:

- `FORTINET-CORE-MIB`;
- `FORTINET-FORTIGATE-MIB`;
- `FORTINET-FORTIMANAGER-FORTIANALYZER-MIB`;
- `IF-MIB`.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.12356
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.2.2.1.2
```

Частые метрики:

- CPU;
- memory;
- sessions;
- interface traffic;
- HA state;
- VPN tunnel state;
- policy/session counters;
- security events via traps.

### 8. Palo Alto Networks

Enterprise:

```text
Palo Alto Networks PEN: 25461
Base OID: 1.3.6.1.4.1.25461
```

Типовые MIB:

- `PAN-COMMON-MIB`;
- `PAN-PRODUCT-MIB`;
- `PAN-TRAPS`;
- `IF-MIB`.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.25461
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.2.2.1.2
```

Частые метрики:

- dataplane CPU;
- management CPU;
- memory;
- sessions;
- global protect/VPN;
- HA;
- interface counters;
- traps for system, threat and HA events.

### 9. Schneider Electric / APC

Enterprise:

```text
APC PEN: 318
Base OID: 1.3.6.1.4.1.318
```

Типовые MIB:

- `PowerNet-MIB`;
- `UPS-MIB`;
- `ENTITY-MIB` where supported.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.33
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.318
```

Частые метрики:

- battery charge;
- runtime remaining;
- battery status;
- input voltage;
- output load;
- temperature;
- UPS alarms;
- on battery / power restored traps.

### 10. Eaton

Enterprise:

```text
Eaton PEN: 534
Base OID: 1.3.6.1.4.1.534
```

Типовые MIB:

- `EATON-OIDS`;
- `XUPS-MIB`;
- `UPS-MIB`.

Что проверять первым:

```bash
snmpget <snmp_options> <ip> 1.3.6.1.2.1.1.2.0
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.33
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.534
```

Частые метрики:

- battery charge;
- battery status;
- runtime remaining;
- input/output voltage;
- output load;
- bypass state;
- environmental probes;
- UPS alarms/traps.

## 8. Дополнительные вендоры, которые часто встречаются

Если нужно расширить справочник, следующими обычно добавляют:

- Dell: enterprise tree для серверов, iDRAC, storage;
- Lenovo: servers and XClarity;
- Arista: switching;
- Extreme Networks: switching;
- Brocade / Broadcom: SAN;
- F5: load balancers;
- Check Point: firewalls;
- Vertiv/Liebert: UPS and cooling;
- Raritan: PDU;
- Delta: UPS and power systems.

## 9. Универсальный порядок первичного разбора нового устройства

### Шаг 1. Проверить system tree

```bash
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.1
```

Записать:

```text
sysDescr:
sysObjectID:
sysName:
sysLocation:
```

### Шаг 2. Проверить interfaces

```bash
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.2.2.1.2
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.2.2.1.8
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.31.1.1.1.6
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.31.1.1.1.10
```

### Шаг 3. Проверить inventory

```bash
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.47
```

### Шаг 4. Проверить sensors

```bash
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.99
```

### Шаг 5. Проверить host resources, если это server-like device

```bash
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.25
```

### Шаг 6. Проверить UPS-MIB, если это UPS/PDU/power equipment

```bash
snmpwalk <snmp_options> <ip> 1.3.6.1.2.1.33
```

### Шаг 7. Проверить vendor enterprise tree

```bash
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.<PEN>
```

Пример для Cisco:

```bash
snmpwalk <snmp_options> <ip> 1.3.6.1.4.1.9
```

## 10. Шаблон для добавления нового vendor profile

```text
Vendor:
Enterprise number:
Base OID:
Device types:
Main MIB files:
Standard MIB support:
Critical metrics:
Trap OID:
Known indexes:
Zabbix template:
CLI baseline:
Notes:
```

## 11. Практический скрипт первичного MIB probe

В репозитории есть скрипт:

```text
lab_repo/common/files/vendor_mib_probe.sh
```

Пример для SNMPv3:

```bash
./vendor_mib_probe.sh \
  --host 192.168.56.40 \
  --version 3 \
  --user zbxsnmp \
  --auth-proto SHA \
  --auth-pass 'AuthPass123!' \
  --priv-proto AES \
  --priv-pass 'PrivPass123!' \
  --enterprise 8072
```

Пример для SNMPv2c:

```bash
./vendor_mib_probe.sh \
  --host 192.168.56.40 \
  --version 2c \
  --community public \
  --enterprise 8072
```

Скрипт проверяет:

- system tree;
- sysObjectID;
- interfaces;
- inventory;
- sensors;
- host resources;
- UPS-MIB;
- vendor enterprise subtree.

## 12. Источники для проверки MIB и enterprise numbers

- IANA Private Enterprise Numbers: https://www.iana.org/assignments/enterprise-numbers/
- Net-SNMP documentation: http://www.net-snmp.org/docs/
- Cisco SNMP Object Navigator: https://snmp.cloudapps.cisco.com/Support/SNMP/do/BrowseOID.do
- Juniper SNMP and MIBs documentation: https://www.juniper.net/documentation/us/en/software/junos/network-mgmt/topics/topic-map/snmp-mibs-supported-by-junos-os.html
- MikroTik SNMP documentation: https://help.mikrotik.com/docs/display/ROS/SNMP
- Fortinet FortiGate MIB files: https://docs.fortinet.com/document/fortigate/latest/administration-guide/614897/snmp-mib-files
- Palo Alto Networks SNMP monitoring and MIBs: https://docs.paloaltonetworks.com/pan-os
- Schneider Electric/APC PowerNet MIB: https://www.apc.com/
- Eaton Network Management Card and MIB documentation: https://www.eaton.com/
