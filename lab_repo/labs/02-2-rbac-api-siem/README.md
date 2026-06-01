# Лабораторная 02-2. RBAC, API token и подготовка SIEM-интеграции

## Цель

Создать роли, пользователей, ограниченный API token, проверить доступ через API и подготовить схему выгрузки audit events в SIEM.

## Что должно получиться

В конце работы:

- созданы 5 учебных ролей;
- созданы user groups;
- созданы тестовые пользователи;
- пользователи привязаны к группам и ролям;
- создан API token для автоматизации;
- token проверен через `apiinfo.version` и `host.get`;
- в audit log найдено тестовое изменение;
- подготовлен пример JSON-выгрузки audit events для SIEM.

## Перед началом: где выполнять шаги

Эта лабораторная в основном выполняется в Zabbix UI. Команды API можно запускать на `zbx-server` или на рабочей станции, если с нее доступен frontend.

Карта выполнения:

- шаги 1-10 выполнять в Zabbix UI через frontend `zbx-server`;
- шаги 11-12 выполнять на `zbx-server` или рабочей станции с доступом к `http://<IP_ZBX_SERVER>/zabbix`;
- шаги 13-14 выполнять в Zabbix UI;
- шаги 15-16 выполнять на `zbx-server` или рабочей станции, где есть `curl` и доступ к API;
- итоговый отчет заполнить после проверки ролей, API token и audit log.

Где менять IP:

- в переменной `ZABBIX_URL` заменить `http://192.168.56.10/zabbix` на URL вашего `zbx-server`;
- в UI при выборе host/group использовать объекты именно своего стенда;
- в скрипте `files/export_audit_sample.sh` IP не зашит в код, он передается через `ZABBIX_URL` при запуске.

## Часть 1. Роли

### Шаг 1. Открыть раздел User roles

**Зачем это делаем:** роли определяют, какие функции интерфейса и API доступны пользователю; без ролевой модели все дальнейшие user/group permissions будут неполными.

В UI открыть:

```text
Administration -> User roles
```

Если в вашей версии Zabbix путь отличается:

```text
Users -> User roles
```

Нажать:

```text
Create user role
```

### Шаг 2. Создать роль `NOC Operator`

**Зачем это делаем:** NOC-пользователь должен видеть состояние мониторинга и проблемы, но не должен менять конфигурацию Zabbix.

Поля:

- `Name`: `NOC Operator`
- `Type`: `User`
- `Access to UI elements`: разрешить `Monitoring`, `Dashboards`, `Problems`, `Latest data`
- `Access to API`: `disabled`
- `Actions`: не разрешать изменение конфигурации

Нажать:

```text
Add
```

Проверка:

- роль появилась в списке;
- у роли нет прав на изменение hosts/templates.

### Шаг 3. Создать роль `DevOps Engineer`

**Зачем это делаем:** DevOps-роль нужна для демонстрации пользователя, который может сопровождать monitored hosts и templates в пределах выделенных host groups.

Поля:

- `Name`: `DevOps Engineer`
- `Type`: `User`
- `Access to UI elements`: разрешить `Monitoring`, `Data collection`, `Dashboards`
- `Access to API`: `optional`, включить только если это требуется преподавателем
- `Actions`: разрешить изменение host/template objects только в учебных группах, если такая настройка доступна

Нажать:

```text
Add
```

Проверка:

- роль создана;
- роль отличается от NOC тем, что имеет доступ к `Data collection`.

### Шаг 4. Создать роль `SecOps Engineer`

**Зачем это делаем:** SecOps-роль показывает отделение задач безопасности: аудит, токены, проверка доступа и контроль изменений.

Поля:

- `Name`: `SecOps Engineer`
- `Type`: `User`
- `Access to UI elements`: разрешить `Monitoring`, `Reports`, `Audit`, `Users/API tokens` если доступно
- `Access to API`: `optional`

Нажать:

```text
Add
```

Проверка:

- роль имеет доступ к audit/security-разделам;
- роль не дублирует DevOps.

### Шаг 5. Создать роль `Auditor`

**Зачем это делаем:** auditor должен проверять состояние и историю изменений без риска случайно изменить мониторинг.

Поля:

- `Name`: `Auditor`
- `Type`: `User`
- `Access`: read-only
- `Access to API`: `disabled` или read-only, если такая детализация доступна
- `Access to UI elements`: `Monitoring`, `Reports`, `Audit`

Нажать:

```text
Add
```

Проверка:

- роль создана;
- у роли нет прав на изменение объектов.

### Шаг 6. Создать роль `API Automation`

**Зачем это делаем:** сервисная роль нужна для API-интеграций; ее права должны быть минимальными и проверяемыми.

Поля:

- `Name`: `API Automation`
- `Type`: `User`
- `Access to UI elements`: минимальный доступ
- `Access to API`: `enabled`
- `Actions`: только те, что нужны для лабораторных API-запросов

Нажать:

```text
Add
```

Проверка:

- роль создана;
- API access включен.

## Часть 2. User groups и users

### Шаг 7. Создать user groups

**Зачем это делаем:** в Zabbix доступ к host groups обычно назначается через user groups; роли отвечают за функции, а группы - за область объектов.

Открыть:

```text
Administration -> User groups
```

Нажать:

```text
Create user group
```

Создать группы:

- `LAB NOC`
- `LAB DevOps`
- `LAB SecOps`
- `LAB Auditors`
- `LAB API Automation`

Для каждой группы задать permissions:

- `Linux servers`: `Read` для NOC/Auditor, `Read-write` для DevOps если требуется
- `Network emulators`: `Read` для NOC/Auditor, `Read-write` для DevOps если требуется
- `Zabbix servers`: `Read` для всех учебных ролей

Проверка:

- все 5 групп есть в списке;
- у каждой группы задана область host groups.

### Шаг 8. Создать пользователей

**Зачем это делаем:** пользователи нужны для практической проверки, что роли и group permissions действительно ограничивают доступ по-разному.

Открыть:

```text
Administration -> Users
```

Нажать:

```text
Create user
```

Создать пользователей:

#### `noc01`

- `Username`: `noc01`
- `Name`: `NOC`
- `Surname`: `Operator`
- `Groups`: `LAB NOC`
- `Password`: `LabPassword123!`
- `Confirm password`: `LabPassword123!`
- `Role`: `NOC Operator`

#### `devops01`

- `Username`: `devops01`
- `Name`: `DevOps`
- `Surname`: `Engineer`
- `Groups`: `LAB DevOps`
- `Password`: `LabPassword123!`
- `Confirm password`: `LabPassword123!`
- `Role`: `DevOps Engineer`

#### `secops01`

- `Username`: `secops01`
- `Name`: `SecOps`
- `Surname`: `Engineer`
- `Groups`: `LAB SecOps`
- `Password`: `LabPassword123!`
- `Confirm password`: `LabPassword123!`
- `Role`: `SecOps Engineer`

#### `auditor01`

- `Username`: `auditor01`
- `Name`: `Audit`
- `Surname`: `Reader`
- `Groups`: `LAB Auditors`
- `Password`: `LabPassword123!`
- `Confirm password`: `LabPassword123!`
- `Role`: `Auditor`

#### `api-automation`

- `Username`: `api-automation`
- `Name`: `API`
- `Surname`: `Automation`
- `Groups`: `LAB API Automation`
- `Password`: `LabPassword123!`
- `Confirm password`: `LabPassword123!`
- `Role`: `API Automation`

Проверка:

- каждый пользователь создан;
- пользователь состоит в правильной группе;
- у пользователя назначена правильная роль.

### Шаг 9. Проверить доступ пользователей через UI

**Зачем это делаем:** проверка логином подтверждает реальное поведение RBAC, а не только заполнение полей в форме.

Выйти из `Admin`.

Войти как:

```text
noc01 / LabPassword123!
```

Проверить:

- доступны `Monitoring`, `Problems`, `Latest data`;
- изменение host/template недоступно.

Войти как:

```text
auditor01 / LabPassword123!
```

Проверить:

- доступен read-only просмотр;
- изменение объектов недоступно.

Вернуться под `Admin` для продолжения лабораторной.

## Часть 3. API token

### Шаг 10. Создать API token

**Зачем это делаем:** token позволяет выполнять API-запросы без передачи пароля пользователя и является правильным механизмом для автоматизации и SIEM-интеграций.

Открыть:

```text
User settings -> API tokens -> Create API token
```

Поля:

- `Name`: `lab-api-automation`
- `User`: `api-automation`, если поле доступно
- `Expires at`: дата окончания курса или пусто для лаборатории
- `Description`: `Token for MT_ZAB_prof API lab`

Нажать:

```text
Add
```

Скопировать token сразу после создания. Повторно он может не отображаться.

Проверка:

- token создан;
- владелец token понятен;
- срок действия зафиксирован.

## Часть 4. Проверка API

### Шаг 11. Проверить `apiinfo.version`

**Зачем это делаем:** этот метод проверяет базовую доступность JSON-RPC API и корректность URL без привязки к правам на объекты.

На `zbx-server` или рабочей станции:

```bash
export ZABBIX_URL='http://192.168.56.10/zabbix'
export ZABBIX_TOKEN='<token>'
```

Выполнить:

```bash
curl -sS -H "Authorization: Bearer ${ZABBIX_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"apiinfo.version","params":{},"id":1}' \
  "${ZABBIX_URL}/api_jsonrpc.php"
```

Ожидаемый результат:

```json
{"jsonrpc":"2.0","result":"7.0.x","id":1}
```

### Шаг 12. Проверить `host.get`

**Зачем это делаем:** `host.get` проверяет уже не только API endpoint, но и права token/user на чтение объектов мониторинга.

Выполнить:

```bash
curl -sS -H "Authorization: Bearer ${ZABBIX_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"host.get","params":{"output":["host","name"],"selectGroups":["name"]},"id":2}' \
  "${ZABBIX_URL}/api_jsonrpc.php"
```

Ожидаемый результат:

- API отвечает JSON;
- `host.get` возвращает hosts, доступные пользователю.

Если `permission denied`:

- проверить роль;
- проверить user groups;
- проверить host group permissions;
- проверить, что token принадлежит нужному пользователю.

## Часть 5. Audit

### Шаг 13. Создать тестовое audit-событие

**Зачем это делаем:** audit log проверяется на реальном изменении; без тестового изменения нечего будет анализировать и передавать в SIEM.

В UI открыть:

```text
Data collection -> Hosts -> srv1
```

Изменить:

- `Description`: `RBAC audit test`

Нажать:

```text
Update
```

Затем вернуть описание обратно или очистить поле и снова нажать `Update`.

### Шаг 14. Проверить Audit log

**Зачем это делаем:** подтверждаем, что Zabbix фиксирует кто, когда и какой объект изменил; это основа для расследований и SIEM-корреляции.

Открыть:

```text
Reports -> Audit log
```

Если путь отличается:

```text
Administration -> Audit log
```

Проверить:

- кто изменил объект;
- какой объект изменен;
- время изменения;
- старое/новое значение, если доступно;
- IP или session details, если доступны в вашей версии.

## Часть 6. Подготовка SIEM export

### Шаг 15. Скопировать скрипт выгрузки audit

**Зачем это делаем:** создаем простой воспроизводимый пример передачи audit events из Zabbix API в JSON-файл, который может забрать SIEM collector.

Учебная схема:

```text
Zabbix audit -> API export script -> JSON file -> SIEM collector
```

Скопировать скрипт:

```bash
cp files/export_audit_sample.sh /usr/local/bin/export_audit_sample.sh
chmod 0755 /usr/local/bin/export_audit_sample.sh
```

Если вы не в каталоге лабораторной:

```bash
cp lab_repo/labs/02-2-rbac-api-siem/files/export_audit_sample.sh /usr/local/bin/export_audit_sample.sh
chmod 0755 /usr/local/bin/export_audit_sample.sh
```

### Шаг 16. Выполнить выгрузку audit

**Зачем это делаем:** проверяем, что API token может читать audit events и что результат можно сохранить в формате, пригодном для дальнейшей передачи в SIEM.

Запустить:

```bash
ZABBIX_URL='http://192.168.56.10/zabbix' \
ZABBIX_TOKEN='<token>' \
/usr/local/bin/export_audit_sample.sh
```

Проверить файл:

```bash
cat /var/tmp/zabbix_audit_sample.json
```

Ожидаемый результат:

- файл существует;
- внутри JSON-ответ Zabbix API;
- есть последние audit records или понятная ошибка прав.

### Шаг 17. Запустить учебный SIEM receiver

Выполнять на `zbx-server` или на отдельной машине, доступной по сети с узла, где запускается export.

Скопировать Python-скрипт:

```bash
cp files/mock_siem_receiver.py /usr/local/bin/mock_siem_receiver.py
chmod 0755 /usr/local/bin/mock_siem_receiver.py
```

Если вы не в каталоге лабораторной:

```bash
cp lab_repo/labs/02-2-rbac-api-siem/files/mock_siem_receiver.py /usr/local/bin/mock_siem_receiver.py
chmod 0755 /usr/local/bin/mock_siem_receiver.py
```

Запустить receiver:

```bash
/usr/local/bin/mock_siem_receiver.py --host 0.0.0.0 --port 8088 --output /var/tmp/mock_siem_events.ndjson
```

Проверить в другом терминале:

```bash
curl -sS http://127.0.0.1:8088/health
```

Ожидаемый ответ:

```json
{
  "status": "ok",
  "service": "mock-siem"
}
```

Если receiver запущен на другой ВМ:

```bash
curl -sS http://<IP_SIEM>:8088/health
```

Если включен firewall:

```bash
firewall-cmd --add-port=8088/tcp --permanent
firewall-cmd --reload
```

### Шаг 18. Передать audit JSON в SIEM receiver

Отправить файл, созданный на шаге 16:

```bash
curl -sS -X POST \
  -H 'Content-Type: application/json' \
  --data-binary @/var/tmp/zabbix_audit_sample.json \
  http://127.0.0.1:8088/events
```

Если receiver на другой ВМ:

```bash
curl -sS -X POST \
  -H 'Content-Type: application/json' \
  --data-binary @/var/tmp/zabbix_audit_sample.json \
  http://<IP_SIEM>:8088/events
```

Проверить принятые события:

```bash
curl -sS http://127.0.0.1:8088/events
tail -n 5 /var/tmp/mock_siem_events.ndjson
```

Ожидаемый результат:

- POST возвращает `status: accepted`;
- в `/var/tmp/mock_siem_events.ndjson` появилась строка с payload из Zabbix API;
- endpoint `/events` показывает последние принятые события.

## Итоговый отчет

```text
Roles created:
Groups created:
Users created:
API token owner:
API methods tested:
Audit test event:
SIEM export path:
SIEM receiver URL:
SIEM receiver output:
Errors:
Conclusion:
```
