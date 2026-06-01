# Лабораторная 01-1. Архитектура, производительность и диагностика Proxy

## Цель

Настроить Zabbix Proxy с нуля, зарегистрировать его в Zabbix UI, перевести минимум два host на сбор через proxy и проверить, что данные продолжают поступать.

## Что должно получиться

В конце работы:

- `zbx-proxy` запущен как active proxy;
- proxy виден в Zabbix UI;
- у proxy есть свежий `Last seen`;
- `srv1` и `srv2` собираются через `proxy-lab-01`;
- agent checks работают;
- есть базовый расчет количества enabled items и values per second;
- есть проверка логов server и proxy.

## Исходные данные

- Zabbix Server IP: `192.168.56.10`
- Zabbix Proxy IP: `192.168.56.20`
- Proxy name: `proxy-lab-01`
- Proxy mode: `Active`
- Hosts via proxy: `srv1`, `srv2`
- Proxy local DB: SQLite
- Proxy DB path: `/var/lib/zabbix/zabbix_proxy.db`
- Zabbix frontend: `http://192.168.56.10/zabbix`

## Перед началом: где выполнять шаги

Замените IP в блоке `Исходные данные` на адреса вашего стенда. В этой лабораторной особенно важны IP `zbx-server`, `zbx-proxy`, `srv1` и `srv2`.

Карта выполнения:

- шаги 1-2 выполнять на `zbx-server`;
- шаги 3-10 выполнять на `zbx-proxy`;
- шаги 11-16 выполнять в Zabbix UI через frontend `zbx-server`;
- шаг 17 выполнять на `zbx-proxy`;
- шаги 18-22 выполнять в Zabbix UI; API-проверку из шага 22 можно выполнять на `zbx-server` или на рабочей станции с доступом к frontend;
- шаги 23-25 выполнять на `zbx-proxy`;
- итоговый отчет заполнить после проверки UI и логов.

Где менять IP:

- в командах `ping`, `nc`, `zabbix_get`;
- в UI-полях `Agent interface -> IP address` для `srv1` и `srv2`;
- в proxy config: `Server=<IP_ZBX_SERVER>`;
- в запуске `files/check_proxy_lab.sh`: `./check_proxy_lab.sh <IP_ZBX_SERVER> <IP_SRV1> <IP_SRV2>`;
- в запуске `files/api_count_items.sh`: `ZABBIX_URL='http://<IP_ZBX_SERVER>/zabbix'`.

## Часть 1. Проверка готовности стенда

### Шаг 1. Проверить Zabbix Server

**Зачем это делаем:** убеждаемся, что центральный Zabbix Server, база данных и frontend уже работают; иначе дальнейшие ошибки proxy или hosts будут следствием неготового server.


Выполнить на `zbx-server`:

```bash
systemctl status zabbix-server --no-pager
systemctl status postgresql --no-pager
systemctl status httpd --no-pager
ss -ltnp | grep 10051
tail -n 50 /var/log/zabbix/zabbix_server.log
```

Ожидаемый результат:

- `zabbix-server` active;
- PostgreSQL active;
- web frontend active;
- порт `10051/tcp` слушает Zabbix Server;
- в логе нет постоянных `database error`, `cannot connect`, `failed`.

Если `zabbix-server` не запущен:

```bash
systemctl restart zabbix-server
journalctl -u zabbix-server -n 100 --no-pager
```

### Шаг 2. Проверить доступность proxy-узла с server

**Зачем это делаем:** подтверждаем сетевую связность от server к proxy до настройки прикладных параметров; так мы отделяем сетевую проблему от ошибки конфигурации Zabbix.


Выполнить на `zbx-server`:

```bash
ping -c 4 192.168.56.20
nc -zv 192.168.56.20 22
```

Ожидаемый результат:

- ICMP проходит;
- SSH-порт доступен.

### Шаг 3. Проверить доступность server с proxy

**Зачем это делаем:** проверяем, что active proxy сможет сам подключиться к Zabbix Server на порт 10051; без этого proxy не получит конфигурацию и не отправит данные.


Выполнить на `zbx-proxy`:

```bash
ping -c 4 192.168.56.10
nc -zv 192.168.56.10 10051
```

Ожидаемый результат:

- proxy видит server;
- порт `10051/tcp` на server доступен.

Если `nc` показывает timeout или refused:

- проверить firewall на `zbx-server`;
- проверить, что `zabbix-server` запущен;
- проверить IP-адрес server.

## Часть 2. Настройка proxy на уровне ОС

### Шаг 4. Проверить установленный пакет proxy

**Зачем это делаем:** убеждаемся, что нужный пакет уже установлен baseline-подготовкой; если пакета нет, дальнейшее редактирование конфигов и запуск сервиса невозможны.


Выполнить на `zbx-proxy`:

```bash
rpm -qa | grep zabbix-proxy
systemctl status zabbix-proxy --no-pager || true
```

Ожидаемый результат:

- установлен пакет `zabbix-proxy-sqlite3`;
- сервис может быть остановлен до настройки, это нормально.

Если пакет не установлен:

```bash
dnf install -y zabbix-proxy-sqlite3 zabbix-agent2 zabbix-get zabbix-sender
```

### Шаг 5. Подготовить каталог локальной БД proxy

**Зачем это делаем:** готовим каталог с правильным владельцем и правами, чтобы proxy мог создать SQLite DB и не упал из-за permission denied.


Выполнить на `zbx-proxy`:

```bash
install -o zabbix -g zabbix -m 0750 -d /var/lib/zabbix
ls -ld /var/lib/zabbix
```

Ожидаемый результат:

```text
drwxr-x--- ... zabbix zabbix ... /var/lib/zabbix
```

### Шаг 6. Сделать резервную копию конфига proxy

**Зачем это делаем:** создаем точку отката перед изменением системного конфига; это позволяет быстро вернуть рабочее состояние при ошибке.


Выполнить на `zbx-proxy`:

```bash
cp /etc/zabbix/zabbix_proxy.conf /etc/zabbix/zabbix_proxy.conf.bak.$(date +%Y%m%d_%H%M%S)
```

Проверить:

```bash
ls -l /etc/zabbix/zabbix_proxy.conf*
```

### Шаг 7. Заполнить обязательные параметры proxy

**Зачем это делаем:** задаем идентичность proxy, адрес server, режим active proxy и параметры локального хранения; это минимальная конфигурация для связи proxy с Zabbix Server.


Открыть файл:

```bash
vim /etc/zabbix/zabbix_proxy.conf
```

Заполнить или изменить строки:

```ini
Hostname=proxy-lab-01
Server=192.168.56.10
ProxyMode=0
DBName=/var/lib/zabbix/zabbix_proxy.db
LogFile=/var/log/zabbix/zabbix_proxy.log
ProxyConfigFrequency=60
ProxyOfflineBuffer=12
StartPollers=5
StartTrappers=5
StartPingers=2
StartDiscoverers=2
CacheSize=64M
HistoryCacheSize=32M
```

Пояснение полей:

- `Hostname`: имя proxy. Должно точно совпадать с именем proxy в Zabbix UI.
- `Server`: IP Zabbix Server.
- `ProxyMode=0`: active proxy. Proxy сам подключается к server.
- `DBName`: путь к SQLite DB proxy.
- `ProxyConfigFrequency=60`: proxy раз в 60 секунд запрашивает конфигурацию у server.
- `ProxyOfflineBuffer=12`: proxy хранит данные до 12 часов при недоступности server.
- `StartPollers`: процессы polling checks.
- `StartTrappers`: процессы приема active agent/sender data.
- `StartPingers`: процессы ICMP checks.
- `CacheSize`: кэш конфигурации proxy.
- `HistoryCacheSize`: кэш history data перед отправкой на server.

Можно свериться с примером:

```bash
cat files/zabbix_proxy.conf.lab.example
```

Если вы находитесь не в каталоге лабораторной, пример лежит здесь:

```text
lab_repo/labs/01-1-proxy-performance/files/zabbix_proxy.conf.lab.example
```

### Шаг 8. Проверить итоговый конфиг

**Зачем это делаем:** ловим опечатки и несогласованные значения до перезапуска сервиса, когда ошибка уже приведет к отказу proxy.


Выполнить на `zbx-proxy`:

```bash
grep -E '^(Hostname|Server|ProxyMode|DBName|LogFile|ProxyConfigFrequency|ProxyOfflineBuffer|StartPollers|StartTrappers|StartPingers|StartDiscoverers|CacheSize|HistoryCacheSize)=' /etc/zabbix/zabbix_proxy.conf
```

Ожидаемый результат:

```text
Hostname=proxy-lab-01
Server=192.168.56.10
ProxyMode=0
DBName=/var/lib/zabbix/zabbix_proxy.db
LogFile=/var/log/zabbix/zabbix_proxy.log
ProxyConfigFrequency=60
ProxyOfflineBuffer=12
StartPollers=5
StartTrappers=5
StartPingers=2
StartDiscoverers=2
CacheSize=64M
HistoryCacheSize=32M
```

### Шаг 9. Открыть firewall proxy

**Зачем это делаем:** разрешаем сетевой трафик, который нужен компоненту лабораторной; закрытый firewall часто выглядит как ошибка приложения.


Выполнить на `zbx-proxy`:

```bash
firewall-cmd --permanent --add-port=10051/tcp
firewall-cmd --reload
firewall-cmd --list-all
```

Ожидаемый результат:

- в списке портов есть `10051/tcp`.

### Шаг 10. Запустить proxy

**Зачем это делаем:** переводим proxy из подготовленного, но неактивного состояния в рабочее и сразу проверяем, что systemd смог запустить сервис.


Выполнить на `zbx-proxy`:

```bash
systemctl enable --now zabbix-proxy
systemctl status zabbix-proxy --no-pager
```

Проверить лог:

```bash
tail -n 100 /var/log/zabbix/zabbix_proxy.log
```

На этом этапе возможна ошибка:

```text
cannot obtain configuration data from server: proxy "proxy-lab-01" not found
```

Это нормально до регистрации proxy в UI.

## Часть 3. Регистрация proxy в Zabbix UI

### Шаг 11. Открыть раздел Proxies

**Зачем это делаем:** переходим к созданию объекта proxy в Zabbix UI; без этого server будет отвергать подключение proxy как неизвестное.


В браузере открыть:

```text
http://192.168.56.10/zabbix
```

Войти:

- Username: `Admin`
- Password: пароль администратора, заданный при подготовке стенда

Перейти:

```text
Administration -> Proxies
```

Нажать:

```text
Create proxy
```

### Шаг 12. Заполнить карточку proxy

**Зачем это делаем:** создаем UI-объект, с которым proxy будет сопоставлен по имени; несовпадение Proxy name и Hostname является типовой причиной ошибки proxy not found.


Заполнить поля:

- `Proxy name`: `proxy-lab-01`
- `Proxy mode`: `Active`
- `Description`: `Lab active proxy for MT_ZAB_prof`
- `Encryption`: `No encryption`

Если в интерфейсе есть поле `Address for active proxy`, оставить пустым или указать:

```text
192.168.56.20
```

Если есть поле `Allowed addresses`, указать:

```text
192.168.56.20
```

Нажать:

```text
Add
```

Важно:

- `Proxy name` должен совпадать с `Hostname=proxy-lab-01` в `/etc/zabbix/zabbix_proxy.conf`;
- режим должен быть `Active`, потому что `ProxyMode=0`;
- TLS пока не включается, он будет в лабораторной 02-1.

### Шаг 13. Проверить Last seen

**Зачем это делаем:** проверяем реальный обмен proxy с server; свежий Last seen подтверждает, что конфигурация и сеть работают вместе.


В UI открыть:

```text
Administration -> Proxies
```

Проверить строку `proxy-lab-01`.

Ожидаемый результат:

- proxy есть в списке;
- `Last seen` обновляется;
- нет статуса unavailable.

На `zbx-proxy` выполнить:

```bash
tail -n 100 /var/log/zabbix/zabbix_proxy.log
```

Ожидаемый результат:

- нет `proxy not found`;
- есть сообщения об успешном обмене конфигурацией;
- нет постоянных `cannot send proxy data`.

## Часть 4. Создание или проверка hosts `srv1` и `srv2`

Если hosts уже существуют в UI, не создавайте дубликаты. Откройте существующие hosts и проверьте поля.

### Шаг 14. Создать host `srv1`

**Зачем это делаем:** создаем первый monitored host, чтобы proxy начал собирать реальные agent-метрики, а не просто подключался к server.


Перейти:

```text
Data collection -> Hosts
```

Нажать:

```text
Create host
```

Заполнить вкладку `Host`:

- `Host name`: `srv1`
- `Visible name`: `srv1`
- `Groups`: выбрать существующую `Linux servers` или создать `Linux servers`
- `Interfaces`: нажать `Add`
- `Interface type`: `Agent`
- `IP address`: `192.168.56.31`
- `DNS name`: оставить пустым
- `Connect to`: `IP`
- `Port`: `10050`
- `Monitored by proxy`: выбрать `proxy-lab-01`

Заполнить вкладку `Templates`:

- нажать `Select`;
- выбрать `Linux by Zabbix agent`;
- нажать `Add` в окне выбора;
- убедиться, что шаблон появился в списке linked templates.

Нажать:

```text
Add
```

### Шаг 15. Создать host `srv2`

**Зачем это делаем:** создаем второй monitored host, чтобы выполнить требование лабораторной о минимум двух host через proxy и сравнить сбор данных.


Заполнить аналогично:

- `Host name`: `srv2`
- `Visible name`: `srv2`
- `Groups`: `Linux servers`
- `Interface type`: `Agent`
- `IP address`: `192.168.56.32`
- `Connect to`: `IP`
- `Port`: `10050`
- `Monitored by proxy`: `proxy-lab-01`
- `Templates`: `Linux by Zabbix agent`

Нажать:

```text
Add
```

### Шаг 16. Если hosts были созданы раньше

**Зачем это делаем:** не допускаем дубликатов и приводим уже существующие hosts к нужным параметрам; это сохраняет чистоту стенда и корректность расчетов.


Для каждого host открыть:

```text
Data collection -> Hosts -> srv1
Data collection -> Hosts -> srv2
```

Проверить и исправить:

- `Monitored by proxy`: `proxy-lab-01`
- `Agent interface IP`: `192.168.56.31` для `srv1`
- `Agent interface IP`: `192.168.56.32` для `srv2`
- `Port`: `10050`
- linked template: `Linux by Zabbix agent`

Сохранить изменения кнопкой:

```text
Update
```

## Часть 5. Проверка сбора данных

### Шаг 17. Проверить agent напрямую с proxy

**Зачем это делаем:** проверяем agent на сетевом и protocol-уровне до анализа UI; так проще понять, проблема в agent, firewall, proxy или Zabbix-конфигурации.


Выполнить на `zbx-proxy`:

```bash
zabbix_get -s 192.168.56.31 -k agent.ping
zabbix_get -s 192.168.56.32 -k agent.ping
zabbix_get -s 192.168.56.31 -k system.hostname
zabbix_get -s 192.168.56.32 -k system.hostname
```

Ожидаемый результат:

```text
1
1
srv1.lab.local
srv2.lab.local
```

Если `zabbix_get` не отвечает:

- проверить firewall на `srv1` или `srv2`;
- проверить `systemctl status zabbix-agent2`;
- проверить `Server=` в `/etc/zabbix/zabbix_agent2.conf`;
- проверить IP agent interface в UI.

### Шаг 18. Проверить Latest data

**Зачем это делаем:** подтверждаем end-to-end сбор метрик в Zabbix: от источника через proxy до frontend.


В UI перейти:

```text
Monitoring -> Latest data
```

Фильтр:

- `Host groups`: `Linux servers`
- `Hosts`: `srv1`, `srv2`
- нажать `Apply`

Проверить:

- появляются свежие значения;
- время `Last check` обновляется;
- нет массового `Unsupported`.

Примеры item, которые должны появиться:

- `Agent ping`
- `Host name of Zabbix agent running`
- `System uptime`
- `CPU utilization`
- `Available memory`
- `Free disk space`

### Шаг 19. Проверить очередь

**Зачем это делаем:** оцениваем задержки в выполнении checks; очередь показывает, справляется ли server/proxy с текущей нагрузкой.


В UI перейти:

```text
Monitoring -> Queue
```

Проверить:

- очередь пустая или маленькая;
- нет большого количества checks старше 5 минут;
- если есть задержки, посмотреть какой host и какой item отстает.

На `zbx-server`:

```bash
tail -n 100 /var/log/zabbix/zabbix_server.log
```

На `zbx-proxy`:

```bash
tail -n 100 /var/log/zabbix/zabbix_proxy.log
```

## Часть 6. Расчет item и vps

### Шаг 20. Посчитать enabled items через UI

**Зачем это делаем:** получаем исходное число checks, из которого дальше рассчитывается учебная нагрузка proxy.


Для `srv1`:

```text
Data collection -> Hosts -> srv1 -> Items
```

В фильтре указать:

- `State`: `Normal`
- `Status`: `Enabled`

Нажать:

```text
Apply
```

Посмотреть количество строк в списке. Записать:

```text
srv1 enabled items: <число>
```

Повторить для `srv2`.

### Шаг 21. Оценить values per second

**Зачем это делаем:** переводим количество item и интервалы обновления в values per second, чтобы оценивать proxy как инженерный компонент с емкостью.


Для каждого host оценить:

```text
vps = количество enabled items / средний интервал обновления в секундах
```

Пример:

```text
srv1:
enabled items = 120
средний update interval = 60s
vps = 120 / 60 = 2.0

srv2:
enabled items = 120
средний update interval = 60s
vps = 120 / 60 = 2.0

Итого через proxy = 4.0 vps
```

Если часть item имеет интервал 30 секунд, считать отдельно:

```text
items 60s: 100 / 60 = 1.67 vps
items 30s: 20 / 30 = 0.67 vps
total = 2.34 vps
```

### Шаг 22. Посчитать через API

**Зачем это делаем:** показываем, как получать те же данные не вручную через UI, а программно через API для повторяемых расчетов и аудита.


В UI создать API token:

```text
User settings -> API tokens -> Create API token
```

Поля:

- `Name`: `lab-item-count`
- `Expires at`: можно оставить пустым для лаборатории или задать дату окончания курса

Скопировать token.

На рабочей машине или на `zbx-server` выполнить:

```bash
cd lab_repo/labs/01-1-proxy-performance
ZABBIX_URL='http://192.168.56.10/zabbix' \
ZABBIX_TOKEN='<token>' \
./files/api_count_items.sh srv1 srv2
```

Ожидаемый результат:

```text
Host: srv1
Enabled items: 120

Host: srv2
Enabled items: 120
```

Числа будут отличаться в зависимости от шаблонов.

## Часть 7. Контролируемая диагностика proxy

### Шаг 23. Проверить процессы proxy

**Зачем это делаем:** смотрим, какие worker-процессы proxy реально запущены, чтобы связать конфиг process pools с runtime-состоянием.


Выполнить на `zbx-proxy`:

```bash
ps -ef | grep '[z]abbix_proxy'
grep -E 'Start(Pollers|Trappers|Pingers|Discoverers)' /etc/zabbix/zabbix_proxy.conf
```

Ожидаемый результат:

- есть процессы `zabbix_proxy`;
- количество process pools соответствует конфигу.

### Шаг 24. Проверить логи до нагрузки

**Зачем это делаем:** фиксируем чистое состояние до дальнейшей нагрузки или изменений; эти логи будут baseline для сравнения.


Выполнить на `zbx-proxy`:

```bash
tail -n 100 /var/log/zabbix/zabbix_proxy.log
grep -iE 'error|failed|cannot|timeout|database' /var/log/zabbix/zabbix_proxy.log | tail -n 30
```

Ожидаемый результат:

- нет постоянных ошибок;
- нет ошибок локальной SQLite DB;
- нет ошибок связи с server.

### Шаг 25. Проверить, что proxy отправляет данные

**Зачем это делаем:** подтверждаем, что данные не только собираются локально, но и уходят через proxy на Zabbix Server.


В UI открыть:

```text
Administration -> Proxies -> proxy-lab-01
```

Проверить:

- `Last seen` свежий;
- proxy не unavailable.

В `Monitoring -> Latest data` проверить свежие значения `srv1` и `srv2`.

## Часть 8. Итоговый отчет

Зафиксировать:

```text
Proxy name:
Proxy mode:
Proxy IP:
Server IP:
Hosts via proxy:
srv1 enabled items:
srv2 enabled items:
Estimated total vps:
Proxy Last seen:
Ошибки в proxy log:
Ошибки в server log:
Вывод:
```

Пример вывода:

```text
Proxy proxy-lab-01 настроен в active mode.
srv1 и srv2 переведены на сбор через proxy.
Latest data обновляется.
Оценочная нагрузка через proxy составляет 4.0 vps.
Критических ошибок в логах proxy и server нет.
```
