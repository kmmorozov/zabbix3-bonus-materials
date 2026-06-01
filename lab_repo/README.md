# Лабораторные работы MT_ZAB_prof

Репозиторий содержит пошаговые инструкции для выполнения лабораторных работ курса **MT_ZAB_prof / Zabbix уровень 3**.

Формат всех инструкций: Markdown.

## Структура

- `common/stand.md` - общая схема стенда, адреса, учетные данные и правила выполнения.
- `common/stand_settings.md` - где менять IP, proxy, agent, SNMP и trap-настройки под выданный стенд.
- `common/credentials.md` - сводный файл логинов, паролей, SNMP credentials и API-переменных.
- `common/snmp_explained.md` - пояснение SNMP: polling, traps, MIB/OID, SNMPv3, proxy и диагностика.
- `common/mib_reference.md` - справочник по MIB/OID для стенда и 10 часто встречающихся вендоров.
- `labs/01-1-proxy-performance/README.md` - настройка Zabbix Proxy, перевод hosts через proxy, расчет нагрузки.
- `labs/01-2-timescaledb/README.md` - включение TimescaleDB для Zabbix Server.
- `labs/02-1-tls/README.md` - TLS для frontend и канала server-proxy.
- `labs/02-2-rbac-api-siem/README.md` - RBAC, API token, аудит и подготовка выгрузки в SIEM.
- `labs/03-1-snmpv3-lld/README.md` - SNMPv3 host, items, LLD по интерфейсам и VLAN.
- `labs/03-2-trap-pipeline/README.md` - SNMP trap pipeline и multi-vendor нормализация.

В каждой лабораторной есть папка `files/`. Если в работе используются скрипты, примеры конфигов или шаблоны, они лежат именно там.

## Базовое состояние стенда

Инструкции рассчитаны на стенд из 5 ВМ:

- `zbx-server` - Zabbix Server, web frontend, PostgreSQL.
- `zbx-proxy` - установленный, но не настроенный Zabbix Proxy.
- `srv1` - Linux host для мониторинга через agent.
- `srv2` - Linux host для мониторинга через agent.
- `snmp-emul` - эмулятор SNMPv3 и источник test traps.

Перед началом лабораторных работ стенд должен быть подготовлен baseline-playbook-ами из каталога `ansible`.

## Перед выполнением

- Получить у преподавателя IP для `zbx-server`, `zbx-proxy`, `srv1`, `srv2`, `snmp-emul`.
- Открыть `common/stand_settings.md`.
- Заменить адреса и параметры в указанных файлах/полях.
- Проверить, что hosts в Zabbix смотрят на proxy, agent разрешает proxy, SNMP доступен с proxy, traps приходят на proxy.

## Важная граница

Baseline-подготовка не выполняет лабораторные действия:

- proxy не настроен и не зарегистрирован в UI;
- hosts еще не переведены на proxy;
- TimescaleDB не включен;
- TLS/PKI не созданы;
- RBAC, users, API tokens и SIEM export не созданы;
- SNMP items, LLD rules и trap items не созданы.

Все это выполняется вручную по инструкциям в этом репозитории.

## Рекомендуемый порядок выполнения

1. Прочитать `common/stand.md`.
2. Выполнить `labs/01-1-proxy-performance/README.md`.
3. Выполнить `labs/01-2-timescaledb/README.md`.
4. Выполнить `labs/02-1-tls/README.md`.
5. Выполнить `labs/02-2-rbac-api-siem/README.md`.
6. Выполнить `labs/03-1-snmpv3-lld/README.md`.
7. Выполнить `labs/03-2-trap-pipeline/README.md`.

## Как работать с командами

- Команды выполнять на той ВМ, которая указана перед блоком.
- Если команда начинается с `sudo`, можно выполнять ее обычным пользователем с правами `sudo`.
- Если вы вошли под `root`, `sudo` можно опускать.
- Все IP-адреса и имена приведены для учебной подсети `192.168.56.0/24`.
- Если используется другая подсеть, замените адреса во всех командах, файлах из `files/` и UI-полях до выполнения шага.

## Обязательная фиксация результата

После каждой лабораторной работы слушатель должен сохранить:

- какие команды были выполнены;
- какие значения были внесены в UI;
- какие проверки показали успешный результат;
- какие ошибки были найдены и как были исправлены;
- итоговый технический вывод.
