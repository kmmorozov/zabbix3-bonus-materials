# Лабораторная 03-2. Trap pipeline и multi-vendor шаблон

## Цель

Настроить прием SNMP traps, запись trap payload в файл для Zabbix, создать trap items, проверить события `linkDown`, `powerLost`, `tempHigh` и описать нормализацию multi-vendor payload.

## Что должно получиться

В конце работы:

- `snmptrapd` работает на `zbx-proxy`;
- traps от `snmp-emul` принимаются на UDP `162`;
- handler пишет строки в файл `SNMPTrapperFile`;
- Zabbix Proxy читает этот файл;
- в Zabbix создан SNMP trap item;
- test trap попадает в `Latest data`;
- для `linkDown`, `powerLost`, `tempHigh` есть понятная схема payload и correlation key.

## Исходные данные

- Trap receiver: `zbx-proxy`, IP `192.168.56.20`
- Trap source: `snmp-emul`, IP `192.168.56.40`
- Trap port: `162/udp`
- Community для test traps: `public`
- Zabbix component reading traps: `zabbix-proxy`
- SNMPTrapperFile: `/var/lib/zabbix/snmptraps/snmptraps.log`
- Handler script: `/usr/local/bin/zabbix-trap-append.sh`
- Host in Zabbix: `snmp-emul`
- Trap item key: `snmptrap.fallback`

## Перед началом: где выполнять шаги

Замените IP trap receiver и trap source на адреса вашего стенда. Trap receiver в этой лабораторной размещается на `zbx-proxy`, а traps отправляются с `snmp-emul`.

Карта выполнения:

- шаги 1-8 выполнять на `zbx-proxy`;
- шаг 9 выполнять на `snmp-emul`;
- шаг 10 выполнять на `zbx-proxy`;
- шаги 11-16 выполнять в Zabbix UI через frontend `zbx-server`;
- шаги 17 выполнять на `snmp-emul`;
- шаг 18 выполнять в Zabbix UI;
- шаги 19-22 выполнять в Zabbix UI;
- шаги 23-24 выполнять как письменное описание в отчете или в рабочем Markdown-файле слушателя;
- диагностику из части 12 выполнять на том хосте, который указан в конкретном подпункте.

Где менять IP:

- в командах `snmptrap` заменить `192.168.56.20` на IP вашего `zbx-proxy`;
- в проверках trap log учитывать IP вашего `snmp-emul` вместо `192.168.56.40`;
- в UI host `snmp-emul` заменить поле `SNMP interface -> IP address` на IP вашего `snmp-emul`;
- при запуске `files/send_test_traps.sh` передать IP proxy первым аргументом: `./send_test_traps.sh <IP_ZBX_PROXY> public all`;
- если trap receiver размещен не на `zbx-proxy`, заменить адрес receiver во всех командах и явно указать это в отчете.

## Часть 1. Что такое SNMP trap

SNMP trap - это асинхронное сообщение от устройства в сторону trap receiver.

Отличие от polling:

- polling: Zabbix сам опрашивает OID через UDP 161;
- trap: устройство само отправляет событие на UDP 162.

В этой лабораторной:

- `snmp-emul` отправляет trap;
- `zbx-proxy` принимает trap через `snmptrapd`;
- handler приводит входящий payload к строке формата Zabbix trap;
- Zabbix Proxy читает `SNMPTrapperFile`;
- item типа `SNMP trap` получает значение.

## Часть 2. Trap OID и varbind

### Trap OID

Trap OID описывает тип события.

Пример стандартного `linkDown`:

```text
1.3.6.1.6.3.1.1.5.3
```

MIB name:

```text
SNMPv2-MIB::linkDown
```

Проверка:

```bash
snmptranslate -On SNMPv2-MIB::linkDown
snmptranslate -Td SNMPv2-MIB::linkDown
```

### Varbind

Varbind - это пара `OID = value` внутри trap.

Пример для linkDown:

```text
IF-MIB::ifIndex.2 = INTEGER: 2
IF-MIB::ifDescr.2 = STRING: GigabitEthernet0/2
IF-MIB::ifOperStatus.2 = INTEGER: down(2)
```

Смысл:

- `ifIndex.2`: индекс интерфейса;
- `ifDescr.2`: имя или описание интерфейса;
- `ifOperStatus.2`: operational status.

## Часть 3. OID для trap-сценариев

| Сценарий | Trap OID | MIB/тип | Назначение |
| --- | --- | --- | --- |
| `linkDown` | `1.3.6.1.6.3.1.1.5.3` | `SNMPv2-MIB::linkDown` | Интерфейс перешел в down |
| `powerLost` | `1.3.6.1.4.1.8072.9999.1` | учебный enterprise OID | Потеря питания UPS |
| `tempHigh` | `1.3.6.1.4.1.8072.9999.2` | учебный enterprise OID | Высокая температура датчика |

Учебные enterprise OID находятся в ветке:

```text
1.3.6.1.4.1.8072
```

Это enterprise branch Net-SNMP. Подветка `9999` используется как учебная.

Важно: `powerLost` и `tempHigh` не являются стандартными MIB-объектами. Это учебные OID для демонстрации multi-vendor нормализации.

## Часть 4. Настройка trap receiver на `zbx-proxy`

### Шаг 1. Установить пакеты

**Зачем это делаем:** убеждаемся, что нужный пакет уже установлен baseline-подготовкой; если пакета нет, дальнейшее редактирование конфигов и запуск сервиса невозможны.


Выполнить на `zbx-proxy`:

```bash
dnf install -y net-snmp net-snmp-utils
```

Проверить:

```bash
rpm -qa | grep net-snmp
```

### Шаг 2. Создать каталог и файл trap log

**Зачем это делаем:** создаем файл, который будет читать Zabbix SNMP trapper; права важны, чтобы handler мог писать traps, а процесс proxy мог их читать.


Выполнить на `zbx-proxy`:

```bash
install -o zabbix -g zabbix -m 0750 -d /var/lib/zabbix/snmptraps
touch /var/lib/zabbix/snmptraps/snmptraps.log
chown zabbix:zabbix /var/lib/zabbix/snmptraps/snmptraps.log
chmod 0640 /var/lib/zabbix/snmptraps/snmptraps.log
ls -l /var/lib/zabbix/snmptraps/snmptraps.log
```

Ожидаемый результат:

```text
-rw-r----- ... zabbix zabbix ... /var/lib/zabbix/snmptraps/snmptraps.log
```

### Шаг 3. Установить handler

**Зачем это делаем:** ставим обработчик, который преобразует stdin от snmptrapd в формат ZBXTRAP, понятный Zabbix.


Скопировать файл:

```bash
cp files/zabbix-trap-append.sh /usr/local/bin/zabbix-trap-append.sh
chmod 0755 /usr/local/bin/zabbix-trap-append.sh
```

Если вы не в каталоге лабораторной:

```bash
cp lab_repo/labs/03-2-trap-pipeline/files/zabbix-trap-append.sh /usr/local/bin/zabbix-trap-append.sh
chmod 0755 /usr/local/bin/zabbix-trap-append.sh
```

Проверить:

```bash
ls -l /usr/local/bin/zabbix-trap-append.sh
bash -n /usr/local/bin/zabbix-trap-append.sh
```

### Шаг 4. Настроить `snmptrapd.conf`

**Зачем это делаем:** настраиваем snmptrapd принимать учебные traps и передавать их в handler.


Сделать backup:

```bash
cp /etc/snmp/snmptrapd.conf /etc/snmp/snmptrapd.conf.bak.$(date +%Y%m%d_%H%M%S) 2>/dev/null || true
```

Открыть:

```bash
vim /etc/snmp/snmptrapd.conf
```

Заполнить:

```conf
disableAuthorization yes
authCommunity log,execute,net public
traphandle default /usr/local/bin/zabbix-trap-append.sh
```

Пояснение:

- `disableAuthorization yes`: разрешает прием traps без строгой авторизации. Допустимо только в изолированной лаборатории.
- `authCommunity log,execute,net public`: разрешает community `public` для логирования, выполнения handler и сетевой обработки.
- `traphandle default`: все traps передаются в handler.

Сравнить с примером:

```bash
cat files/snmptrapd.conf.lab
```

### Шаг 5. Открыть firewall

**Зачем это делаем:** разрешаем сетевой трафик, который нужен компоненту лабораторной; закрытый firewall часто выглядит как ошибка приложения.


Выполнить на `zbx-proxy`:

```bash
firewall-cmd --permanent --add-port=162/udp
firewall-cmd --reload
firewall-cmd --list-all
```

Ожидаемый результат:

- в ports есть `162/udp`.

### Шаг 6. Запустить `snmptrapd`

**Зачем это делаем:** запускаем receiver и проверяем, что UDP 162 действительно слушается.


Выполнить на `zbx-proxy`:

```bash
systemctl enable --now snmptrapd
systemctl status snmptrapd --no-pager
ss -lunp | grep ':162'
```

Ожидаемый результат:

- `snmptrapd` active;
- UDP `162` слушается.

## Часть 5. Настройка Zabbix Proxy на чтение trap file

### Шаг 7. Открыть конфиг proxy

**Зачем это делаем:** включаем в proxy процесс SNMP trapper и указываем файл, из которого он будет читать подготовленные trap-сообщения.


Выполнить на `zbx-proxy`:

```bash
cp /etc/zabbix/zabbix_proxy.conf /etc/zabbix/zabbix_proxy.conf.bak.traps.$(date +%Y%m%d_%H%M%S)
vim /etc/zabbix/zabbix_proxy.conf
```

Добавить или изменить:

```ini
StartSNMPTrapper=1
SNMPTrapperFile=/var/lib/zabbix/snmptraps/snmptraps.log
```

Пояснение:

- `StartSNMPTrapper=1`: включает процесс Zabbix SNMP trapper на proxy.
- `SNMPTrapperFile`: файл, который читает Zabbix trapper.

### Шаг 8. Перезапустить proxy

**Зачем это делаем:** применяем настройки trapper и проверяем, что proxy не ругается на файл, права или формат.


Выполнить на `zbx-proxy`:

```bash
systemctl restart zabbix-proxy
systemctl status zabbix-proxy --no-pager
tail -n 100 /var/log/zabbix/zabbix_proxy.log
```

Ожидаемый результат:

- proxy active;
- в логе нет ошибок чтения `SNMPTrapperFile`;
- нет ошибок прав на файл.

Если ошибка прав:

```bash
ls -ld /var/lib/zabbix/snmptraps
ls -l /var/lib/zabbix/snmptraps/snmptraps.log
restorecon -Rv /var/lib/zabbix/snmptraps || true
systemctl restart zabbix-proxy
```

## Часть 6. Отправка тестового trap

### Шаг 9. Отправить linkDown с `snmp-emul`

**Зачем это делаем:** генерируем стандартный тестовый trap, чтобы проверить транспорт от источника до receiver.


Выполнить на `snmp-emul`:

```bash
snmptrap -v 2c -c public 192.168.56.20 '' 1.3.6.1.6.3.1.1.5.3 \
  1.3.6.1.2.1.2.2.1.1.2 i 2 \
  1.3.6.1.2.1.2.2.1.2.2 s "GigabitEthernet0/2" \
  1.3.6.1.2.1.2.2.1.8.2 i 2
```

Пояснение varbind:

- `1.3.6.1.2.1.2.2.1.1.2 i 2`: `ifIndex.2 = 2`;
- `1.3.6.1.2.1.2.2.1.2.2 s "GigabitEthernet0/2"`: `ifDescr.2`;
- `1.3.6.1.2.1.2.2.1.8.2 i 2`: `ifOperStatus.2 = down`.

### Шаг 10. Проверить raw прием на `zbx-proxy`

**Зачем это делаем:** убеждаемся, что trap дошел до snmptrapd и был записан handler-ом в формат ZBXTRAP.


Выполнить на `zbx-proxy`:

```bash
journalctl -u snmptrapd -n 50 --no-pager
tail -n 20 /var/lib/zabbix/snmptraps/snmptraps.log
```

Ожидаемый результат:

- в journal виден прием trap;
- в `snmptraps.log` есть строка с `ZBXTRAP`;
- в строке есть IP источника `192.168.56.40`;
- payload содержит trap OID или varbind.

Формат строки для Zabbix:

```text
2026-06-02T12:00:00+0300 ZBXTRAP 192.168.56.40 <payload>
```

Zabbix использует IP после `ZBXTRAP`, чтобы сопоставить trap с host interface.

## Часть 7. Создание trap item в Zabbix

### Шаг 11. Проверить host `snmp-emul`

**Зачем это делаем:** проверяем, что Zabbix сможет сопоставить trap с правильным host по IP SNMP interface.


В UI открыть:

```text
Data collection -> Hosts -> snmp-emul
```

Проверить:

- host существует;
- `Monitored by proxy`: `proxy-lab-01`;
- есть SNMP interface с IP `192.168.56.40`;
- host enabled.

Если host отсутствует, создать:

- `Host name`: `snmp-emul`
- `Visible name`: `snmp-emul`
- `Groups`: `Network emulators`
- `Monitored by proxy`: `proxy-lab-01`
- Interface type: `SNMP`
- IP: `192.168.56.40`
- Port: `161`

### Шаг 12. Создать fallback trap item

**Зачем это делаем:** создаем универсальный item для первичной проверки traps, которые пока не распределены по конкретным regexp.


Открыть:

```text
Data collection -> Hosts -> snmp-emul -> Items -> Create item
```

Заполнить поля:

- `Name`: `SNMP trap fallback`
- `Type`: `SNMP trap`
- `Key`: `snmptrap.fallback`
- `Type of information`: `Log`
- `History storage period`: `7d`
- `Trends storage period`: оставить пустым
- `Log time format`: оставить пустым
- `Enabled`: yes

Tags:

- `component`: `snmptrap`
- `trap`: `fallback`

Нажать:

```text
Add
```

Пояснение:

- `snmptrap.fallback` принимает traps, которые не подошли под более конкретные `snmptrap["regexp"]` items;
- для первой проверки это самый удобный item.

### Шаг 13. Отправить trap еще раз

**Зачем это делаем:** повторяем отправку уже после создания item, чтобы увидеть trap в Latest data.


Выполнить на `snmp-emul`:

```bash
snmptrap -v 2c -c public 192.168.56.20 '' 1.3.6.1.6.3.1.1.5.3 \
  1.3.6.1.2.1.2.2.1.1.2 i 2 \
  1.3.6.1.2.1.2.2.1.2.2 s "GigabitEthernet0/2" \
  1.3.6.1.2.1.2.2.1.8.2 i 2
```

В UI открыть:

```text
Monitoring -> Latest data
```

Фильтр:

- `Host`: `snmp-emul`
- `Name`: `trap`

Ожидаемый результат:

- item `SNMP trap fallback` получает новое значение;
- `Last check` обновляется;
- значение содержит linkDown payload.

## Часть 8. Конкретные trap items

### Шаг 14. Создать item для linkDown

**Зачем это делаем:** создаем отдельный item для стандартного linkDown, чтобы выделить сетевые события из общего trap-потока.


Создать item:

- `Name`: `SNMP trap linkDown`
- `Type`: `SNMP trap`
- `Key`: `snmptrap["1.3.6.1.6.3.1.1.5.3|linkDown"]`
- `Type of information`: `Log`
- `History storage period`: `7d`

Tags:

- `component`: `snmptrap`
- `event_type`: `linkDown`

Пояснение:

- регулярное выражение в key ищет trap OID или слово `linkDown`;
- если handler пишет numeric OID, сработает numeric часть;
- если `snmptrapd` резолвит MIB name, сработает `linkDown`.

### Шаг 15. Создать item для powerLost

**Зачем это делаем:** создаем отдельный item для учебного powerLost, чтобы показать vendor-specific trap matching.


Создать item:

- `Name`: `SNMP trap powerLost`
- `Type`: `SNMP trap`
- `Key`: `snmptrap["1.3.6.1.4.1.8072.9999.1|powerLost"]`
- `Type of information`: `Log`
- `History storage period`: `7d`

Tags:

- `component`: `snmptrap`
- `event_type`: `powerLost`

### Шаг 16. Создать item для tempHigh

**Зачем это делаем:** создаем отдельный item для учебного tempHigh, чтобы показать мониторинг инженерного события через trap.


Создать item:

- `Name`: `SNMP trap tempHigh`
- `Type`: `SNMP trap`
- `Key`: `snmptrap["1.3.6.1.4.1.8072.9999.2|tempHigh"]`
- `Type of information`: `Log`
- `History storage period`: `7d`

Tags:

- `component`: `snmptrap`
- `event_type`: `tempHigh`

## Часть 9. Отправка трех сценариев

### Шаг 17. Использовать готовый скрипт

**Зачем это делаем:** используем готовый скрипт, чтобы воспроизводимо генерировать все учебные trap-сценарии.


На `snmp-emul` скопировать:

```bash
cp files/send_test_traps.sh /usr/local/bin/send_test_traps.sh
chmod 0755 /usr/local/bin/send_test_traps.sh
```

Если вы не в каталоге лабораторной:

```bash
cp lab_repo/labs/03-2-trap-pipeline/files/send_test_traps.sh /usr/local/bin/send_test_traps.sh
chmod 0755 /usr/local/bin/send_test_traps.sh
```

Отправить все traps:

```bash
/usr/local/bin/send_test_traps.sh 192.168.56.20 public all
```

Отправить только один сценарий:

```bash
/usr/local/bin/send_test_traps.sh 192.168.56.20 public linkDown
/usr/local/bin/send_test_traps.sh 192.168.56.20 public powerLost
/usr/local/bin/send_test_traps.sh 192.168.56.20 public tempHigh
```

### Шаг 18. Проверить Latest data

**Зачем это делаем:** подтверждаем end-to-end путь trap-сообщения: `snmp-emul -> snmptrapd -> handler -> SNMPTrapperFile -> Zabbix item`.


В UI открыть:

```text
Monitoring -> Latest data
```

Фильтр:

- `Host`: `snmp-emul`
- `Name`: `SNMP trap`

Проверить:

- `SNMP trap linkDown` получил linkDown;
- `SNMP trap powerLost` получил powerLost;
- `SNMP trap tempHigh` получил tempHigh;
- fallback item получает только то, что не подошло под конкретные trap items.

## Часть 10. Trigger для trap

### Шаг 19. Создать trigger для linkDown

**Зачем это делаем:** создаем problem event для linkDown, чтобы trap стал не просто логом, а событием мониторинга.


Открыть:

```text
Data collection -> Hosts -> snmp-emul -> Triggers -> Create trigger
```

Поля:

- `Name`: `SNMP trap: linkDown on snmp-emul`
- `Severity`: `Average`
- `Expression`:

```text
count(/snmp-emul/snmptrap["1.3.6.1.6.3.1.1.5.3|linkDown"],5m)>0
```

Tags:

- `component`: `snmptrap`
- `event_type`: `linkDown`

### Шаг 20. Создать trigger для powerLost

**Зачем это делаем:** создаем problem event высокой важности для потери питания.


Поля:

- `Name`: `SNMP trap: power lost`
- `Severity`: `High`
- `Expression`:

```text
count(/snmp-emul/snmptrap["1.3.6.1.4.1.8072.9999.1|powerLost"],5m)>0
```

Tags:

- `component`: `power`
- `event_type`: `powerLost`

### Шаг 21. Создать trigger для tempHigh

**Зачем это делаем:** создаем warning-событие для высокой температуры.


Поля:

- `Name`: `SNMP trap: high temperature`
- `Severity`: `Warning`
- `Expression`:

```text
count(/snmp-emul/snmptrap["1.3.6.1.4.1.8072.9999.2|tempHigh"],5m)>0
```

Tags:

- `component`: `temperature`
- `event_type`: `tempHigh`

### Шаг 22. Проверить Problems

**Зачем это делаем:** проверяем итоговый пользовательский эффект: trap должен появиться как problem с severity и tags.


Отправить traps:

```bash
/usr/local/bin/send_test_traps.sh 192.168.56.20 public all
```

В UI открыть:

```text
Monitoring -> Problems
```

Ожидаемый результат:

- появляются problems по созданным triggers;
- severity соответствует настройке;
- tags отображаются.

## Часть 11. Multi-vendor нормализация

### Шаг 23. Определить поля нормализованного события

**Зачем это делаем:** выделяем стабильные поля события, чтобы разные vendor payload можно было привести к общей модели.


Для любого trap привести данные к полям:

- `device`: устройство или host;
- `event_type`: тип события;
- `component`: интерфейс, UPS, sensor;
- `severity`: важность;
- `correlation_key`: ключ корреляции;
- `message`: человекочитаемое сообщение.

Пример для linkDown:

```text
device=snmp-emul
event_type=linkDown
component=GigabitEthernet0/2
severity=average
correlation_key=snmp-emul:GigabitEthernet0/2:linkDown
message=Interface GigabitEthernet0/2 is down
```

Пример для powerLost:

```text
device=ups-01
event_type=powerLost
component=input-power
severity=critical
correlation_key=ups-01:input-power:powerLost
message=UPS input power lost
```

Пример для tempHigh:

```text
device=sensor-room-01
event_type=tempHigh
component=temperature
severity=warning
correlation_key=sensor-room-01:temperature:tempHigh
message=Temperature is above threshold
```

### Шаг 24. Описать vendor-specific mapping

**Зачем это делаем:** документируем, как конкретные vendor OID и varbind превращаются в единый формат для операторов и SIEM.


Заполнить таблицу:

| Vendor/source | Trap OID | Event type | Component source | Severity source |
| --- | --- | --- | --- | --- |
| Standard IF-MIB | `1.3.6.1.6.3.1.1.5.3` | `linkDown` | `ifDescr` | fixed `average` |
| Lab UPS | `1.3.6.1.4.1.8072.9999.1` | `powerLost` | varbind device/component | varbind severity |
| Lab Sensor | `1.3.6.1.4.1.8072.9999.2` | `tempHigh` | varbind sensor name | fixed `warning` |

## Часть 12. Диагностика ошибок

### Trap не приходит в `snmptrapd`

На `zbx-proxy`:

```bash
systemctl status snmptrapd --no-pager
ss -lunp | grep ':162'
firewall-cmd --list-all
journalctl -u snmptrapd -n 100 --no-pager
```

На `snmp-emul`:

```bash
ping -c 4 192.168.56.20
snmptrap -v 2c -c public 192.168.56.20 '' 1.3.6.1.6.3.1.1.5.3
```

### Trap есть в journal, но нет в `snmptraps.log`

Проверить:

```bash
cat /etc/snmp/snmptrapd.conf
ls -l /usr/local/bin/zabbix-trap-append.sh
bash -n /usr/local/bin/zabbix-trap-append.sh
ls -ld /var/lib/zabbix/snmptraps
ls -l /var/lib/zabbix/snmptraps/snmptraps.log
```

### Trap есть в файле, но нет в Zabbix

Проверить:

```bash
grep -E '^(StartSNMPTrapper|SNMPTrapperFile)=' /etc/zabbix/zabbix_proxy.conf
systemctl status zabbix-proxy --no-pager
tail -n 100 /var/log/zabbix/zabbix_proxy.log
tail -n 20 /var/lib/zabbix/snmptraps/snmptraps.log
```

В UI проверить:

- host `snmp-emul` monitored by proxy;
- SNMP interface IP `192.168.56.40`;
- item type `SNMP trap`;
- key правильный;
- host enabled.

## Часть 13. Итоговый отчет

Заполнить:

```text
Trap receiver:
Trap source:
SNMPTrapperFile:
Handler:
Созданные trap items:
Созданные triggers:
Проверенные trap OID:
Пример строки ZBXTRAP:
Пример latest data:
Problems created:
Multi-vendor mapping:
Ошибки:
Итоговый вывод:
```

Пример вывода:

```text
Trap pipeline настроен на zbx-proxy.
snmptrapd принимает UDP 162.
Handler пишет ZBXTRAP-строки в /var/lib/zabbix/snmptraps/snmptraps.log.
Zabbix Proxy читает файл, trap items получают linkDown, powerLost и tempHigh.
Для трех сценариев описаны normalized fields и correlation_key.
```
