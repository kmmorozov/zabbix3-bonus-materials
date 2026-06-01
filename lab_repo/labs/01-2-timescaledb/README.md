# Лабораторная 01-2. Настройка TimescaleDB для Zabbix Server

## Цель

Включить TimescaleDB для PostgreSQL backend Zabbix Server и применить Zabbix schema для hypertables.

## Важное замечание по Rocky Linux 10

Перед выполнением лабораторной нужно проверить, доступен ли пакет TimescaleDB для PostgreSQL 16 и Rocky/RHEL 10 в вашей сети или локальном зеркале.

Если пакет недоступен, лабораторная выполняется как демонстрация проверки готовности и фиксации блокера:

```text
TimescaleDB package for Rocky/RHEL 10 and PostgreSQL 16 is not available in configured repositories.
```

## Исходные данные

- Host: `zbx-server`
- PostgreSQL DB: `zabbix`
- PostgreSQL user: `zabbix`
- PostgreSQL password: `zabbix_lab_2026`
- PostgreSQL major version: `16`
- Zabbix SQL scripts path: `/usr/share/zabbix-sql-scripts/postgresql`

## Перед началом: где выполнять шаги

Эта лабораторная выполняется только на `zbx-server`, потому что TimescaleDB включается в PostgreSQL backend Zabbix Server.

Карта выполнения:

- шаги 1-13 выполнять на `zbx-server`;
- шаг 14 проверять в браузере через frontend `zbx-server`;
- шаг 15 выполнять через Zabbix UI и, при необходимости, через shell на `zbx-server`;
- итоговый отчет заполнить на основе вывода PostgreSQL, статуса `zabbix-server` и проверки новых данных в UI.

Где менять IP:

- в этой лабораторной почти все действия локальные на `zbx-server`;
- если в проверке frontend используется URL, заменить `http://192.168.56.10/zabbix` на `http://<IP_ZBX_SERVER>/zabbix` или на выданный FQDN.

## Часть 1. Проверка PostgreSQL backend

### Шаг 1. Проверить сервисы

**Зачем это делаем:** проверяем, что Zabbix сейчас действительно использует PostgreSQL и работает стабильно до изменения storage layer.


На `zbx-server`:

```bash
systemctl status zabbix-server --no-pager
systemctl status postgresql --no-pager
grep -E '^(DBHost|DBName|DBUser|DBPassword)=' /etc/zabbix/zabbix_server.conf
```

Ожидаемый результат:

- `zabbix-server` active;
- `postgresql` active;
- `DBHost=127.0.0.1`;
- `DBName=zabbix`;
- `DBUser=zabbix`.

### Шаг 2. Проверить версию PostgreSQL

**Зачем это делаем:** фиксируем major-версию PostgreSQL и активный конфиг, потому что пакет TimescaleDB должен точно соответствовать этой версии.


На `zbx-server`:

```bash
sudo -u postgres psql -d postgres -c "SHOW server_version;"
sudo -u postgres psql -d postgres -c "SHOW config_file;"
sudo -u postgres psql -d postgres -c "SHOW shared_preload_libraries;"
```

Записать:

```text
PostgreSQL version:
Config file:
shared_preload_libraries before:
```

### Шаг 3. Проверить доступность TimescaleDB-пакетов

**Зачем это делаем:** заранее выясняем, доступен ли совместимый TimescaleDB-пакет; без него нельзя безопасно продолжать лабораторную на Rocky Linux 10.


На `zbx-server`:

```bash
dnf search timescaledb
dnf list '*timescaledb*'
```

Если есть пакет вида `timescaledb-2-postgresql-16` или аналогичный для PostgreSQL 16, продолжить.

Если пакета нет, зафиксировать блокер и не менять БД:

```text
TimescaleDB package not found.
Configured repos:
```

Проверить репозитории:

```bash
dnf repolist
```

## Часть 2. Установка TimescaleDB

### Шаг 4. Установить пакет

**Зачем это делаем:** устанавливаем расширение, которое добавит поддержку hypertables и оптимизацию хранения history/trends для Zabbix.


Вариант 1:

```bash
dnf install -y timescaledb-2-postgresql-16 timescaledb-tools
```

Вариант 2, если в вашем репозитории другое имя:

```bash
dnf install -y <имя_пакета_timescaledb_для_postgresql_16> timescaledb-tools
```

Проверить:

```bash
rpm -qa | grep -i timescale
```

Ожидаемый результат:

- установлен пакет TimescaleDB именно под PostgreSQL 16.

## Часть 3. Подготовка PostgreSQL

### Шаг 5. Сделать backup PostgreSQL config

**Зачем это делаем:** создаем точку отката перед изменением системного конфига; это позволяет быстро вернуть рабочее состояние при ошибке.


На `zbx-server`:

```bash
PG_CONF=$(sudo -u postgres psql -tAc "SHOW config_file;" | xargs)
echo "$PG_CONF"
cp "$PG_CONF" "${PG_CONF}.bak.before_timescaledb.$(date +%Y%m%d_%H%M%S)"
```

### Шаг 6. Добавить TimescaleDB в preload

**Зачем это делаем:** подключаем библиотеку TimescaleDB на уровне PostgreSQL startup; без preload расширение не сможет работать корректно.


Открыть:

```bash
vim "$PG_CONF"
```

Найти или добавить:

```conf
shared_preload_libraries = 'timescaledb'
```

Если уже есть другие библиотеки, добавить через запятую:

```conf
shared_preload_libraries = 'timescaledb,pg_stat_statements'
```

Проверить:

```bash
grep '^shared_preload_libraries' "$PG_CONF"
```

### Шаг 7. Перезапустить PostgreSQL

**Зачем это делаем:** применяем изменение preload и сразу проверяем, что PostgreSQL стартует с новой библиотекой.


```bash
systemctl restart postgresql
systemctl status postgresql --no-pager
sudo -u postgres psql -d postgres -c "SHOW shared_preload_libraries;"
```

Ожидаемый результат:

- PostgreSQL active;
- `shared_preload_libraries` содержит `timescaledb`.

Если PostgreSQL не стартует:

```bash
journalctl -u postgresql -n 100 --no-pager
cp "${PG_CONF}.bak.before_timescaledb.<timestamp>" "$PG_CONF"
systemctl restart postgresql
```

## Часть 4. Backup БД Zabbix

### Шаг 8. Сделать dump

**Зачем это делаем:** создаем резервную копию данных Zabbix перед изменением схемы БД; это обязательная защита от неудачного schema migration.


На `zbx-server`:

```bash
mkdir -p /var/tmp/zabbix-backup
sudo -u postgres pg_dump -Fc zabbix > /var/tmp/zabbix-backup/zabbix_before_timescaledb.dump
ls -lh /var/tmp/zabbix-backup/zabbix_before_timescaledb.dump
```

Ожидаемый результат:

- dump создан;
- размер больше 0.

### Шаг 9. Остановить Zabbix Server

**Зачем это делаем:** останавливаем Zabbix Server, чтобы он не писал history/trends во время изменения схемы PostgreSQL.


```bash
systemctl stop zabbix-server
systemctl status zabbix-server --no-pager || true
```

Ожидаемый результат:

- Zabbix Server остановлен;
- PostgreSQL продолжает работать.

## Часть 5. Включение расширения в БД

### Шаг 10. Создать extension

**Зачем это делаем:** создаем TimescaleDB extension внутри базы Zabbix; установка RPM сама по себе еще не включает расширение в конкретной БД.


```bash
PGPASSWORD='zabbix_lab_2026' psql -h 127.0.0.1 -U zabbix -d zabbix -c "CREATE EXTENSION IF NOT EXISTS timescaledb;"
```

Проверить:

```bash
PGPASSWORD='zabbix_lab_2026' psql -h 127.0.0.1 -U zabbix -d zabbix -c "\dx"
PGPASSWORD='zabbix_lab_2026' psql -h 127.0.0.1 -U zabbix -d zabbix -c "SELECT extname, extversion FROM pg_extension WHERE extname='timescaledb';"
```

Ожидаемый результат:

- в списке есть `timescaledb`.

### Шаг 11. Найти schema.sql Zabbix для TimescaleDB

**Зачем это делаем:** применяем Zabbix-specific TimescaleDB schema и проверяем, что таблицы history/trends были переведены в hypertables.


```bash
find /usr/share -path '*zabbix*timescaledb*schema.sql'
```

Ожидаемый вариант:

```text
/usr/share/zabbix-sql-scripts/postgresql/timescaledb/schema.sql
```

Если файл не найден:

```bash
rpm -ql zabbix-sql-scripts | grep -i timescale
```

### Шаг 12. Применить schema.sql

**Зачем это делаем:** находим официальный SQL-скрипт Zabbix для перевода history/trends таблиц в hypertables.


```bash
PGPASSWORD='zabbix_lab_2026' psql -h 127.0.0.1 -U zabbix -d zabbix -f /usr/share/zabbix-sql-scripts/postgresql/timescaledb/schema.sql
```

Если путь отличается, подставить найденный путь.

Проверить hypertables:

```bash
PGPASSWORD='zabbix_lab_2026' psql -h 127.0.0.1 -U zabbix -d zabbix -c "SELECT hypertable_name FROM timescaledb_information.hypertables ORDER BY hypertable_name;"
PGPASSWORD='zabbix_lab_2026' psql -h 127.0.0.1 -U zabbix -d zabbix -c "SELECT count(*) AS hypertables_count FROM timescaledb_information.hypertables;"
```

Ожидаемый результат:

- есть hypertables для history/trends;
- count больше 0.

## Часть 6. Возврат Zabbix Server в работу

### Шаг 13. Запустить Zabbix Server

**Зачем это делаем:** возвращаем Zabbix Server в работу после изменения БД и проверяем, что он совместим с новой схемой.


```bash
systemctl start zabbix-server
systemctl status zabbix-server --no-pager
tail -n 100 /var/log/zabbix/zabbix_server.log
```

Ожидаемый результат:

- Zabbix Server active;
- нет database error;
- нет сообщений о несовместимости schema.

### Шаг 14. Проверить frontend

**Зачем это делаем:** убеждаемся, что web-интерфейс и PHP-конфигурация продолжают работать после изменения backend storage.


Открыть:

```text
http://192.168.56.10/zabbix
```

Проверить:

- UI открывается;
- login работает;
- `Monitoring -> Latest data` обновляется.

### Шаг 15. Проверить новые данные

**Зачем это делаем:** проверяем, что после включения TimescaleDB Zabbix продолжает записывать и показывать свежие метрики.


В UI открыть:

```text
Monitoring -> Latest data
```

Фильтр:

- host `srv1` или `srv2`;
- проверить свежие timestamps.

На `zbx-server`:

```bash
grep -iE 'database|timescaledb|housekeeper|slow query|error' /var/log/zabbix/zabbix_server.log | tail -n 50
```

## Итоговый отчет

Заполнить:

```text
PostgreSQL version:
TimescaleDB package:
TimescaleDB extension version:
Hypertables count:
Backup path:
Zabbix Server status after change:
Frontend status:
Errors:
Conclusion:
```

Пример:

```text
TimescaleDB extension включен в БД zabbix.
Zabbix schema.sql применен.
Hypertables созданы.
Zabbix Server запущен, данные продолжают поступать.
```
