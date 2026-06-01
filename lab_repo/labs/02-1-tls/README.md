# Лабораторная 02-1. TLS для frontend и server-proxy

## Цель

Создать учебную PKI, включить HTTPS для Zabbix frontend и настроить шифрование канала между Zabbix Server и Zabbix Proxy.

## Исходные данные

- Frontend FQDN: `zbx-server.lab.local`
- Frontend IP: `192.168.56.10`
- Proxy name: `proxy-lab-01`
- Server cert path: `/etc/zabbix/ssl/server.crt`
- Server key path: `/etc/zabbix/ssl/server.key`
- Proxy cert path: `/etc/zabbix/ssl/proxy.crt`
- Proxy key path: `/etc/zabbix/ssl/proxy.key`
- CA cert path: `/etc/zabbix/ssl/rootCA.crt`
- PSK identity: `proxy-lab-01-psk`
- PSK file on proxy: `/etc/zabbix/ssl/proxy-lab-01.psk`

## Перед началом: где выполнять шаги

Замените IP и FQDN на значения вашего стенда до генерации сертификатов. Если оставить учебный IP в SAN, браузер и TLS-проверки будут считать сертификат неправильным для вашей ВМ.

Карта выполнения:

- шаги 1-5 выполнять на `zbx-server`;
- шаг 6: команду `scp` выполнять с `zbx-server`, установку файлов выполнять на `zbx-proxy`;
- шаги 7-10 выполнять на `zbx-server`;
- шаг 11 выполнять на `zbx-proxy`;
- шаг 12 выполнять в Zabbix UI через frontend `zbx-server`;
- шаг 13 выполнять на `zbx-server` и `zbx-proxy`.
- шаги 14-18 выполнять только если вместо certificate-based TLS нужен вариант с PSK.

Где менять IP и имена:

- `Frontend FQDN` заменить на DNS-имя вашего `zbx-server`, если оно отличается;
- `Frontend IP` заменить на IP вашего `zbx-server`;
- в `server.ext` заменить `IP:192.168.56.10` на `IP:<IP_ZBX_SERVER>`;
- в `proxy.ext` заменить `IP:192.168.56.20` на `IP:<IP_ZBX_PROXY>`;
- в команде `scp` заменить `192.168.56.20` на IP вашего `zbx-proxy`;
- в URL проверки HTTPS заменить `zbx-server.lab.local`, если в вашем стенде другое имя;
- в `files/zabbix-ssl.conf` заменить `ServerName`, если FQDN отличается от `zbx-server.lab.local`.
- для PSK-варианта IP менять не нужно; нужно, чтобы `Server=<IP_ZBX_SERVER>` уже был правильно задан в `/etc/zabbix/zabbix_proxy.conf`.

## Часть 1. Создание учебной PKI

### Шаг 1. Создать каталог

создаем отдельное рабочее место для ключей, CSR, сертификатов и extension-файлов, чтобы не смешивать PKI с системными каталогами.


На `zbx-server`:

```bash
mkdir -p ~/zabbix-pki
cd ~/zabbix-pki
```

### Шаг 2. Создать Root CA

создаем корневой центр сертификации лаборатории, которым будут подписаны frontend, server и proxy сертификаты.


```bash
openssl genrsa -out rootCA.key 4096
openssl req -x509 -new -nodes -key rootCA.key -sha256 -days 3650 \
  -out rootCA.crt \
  -subj "/C=RU/O=MT LAB/CN=Zabbix Lab Root CA"
```

Проверить:

```bash
openssl x509 -in rootCA.crt -noout -subject -issuer -dates
```

### Шаг 3. Создать сертификат frontend/server

выпускаем сертификат для HTTPS frontend и server-side TLS, чтобы клиенты могли проверить имя `zbx-server.lab.local` и IP `192.168.56.10`.


```bash
openssl genrsa -out server.key 2048
openssl req -new -key server.key -out server.csr -subj "/C=RU/O=MT LAB/CN=zbx-server.lab.local"
cat > server.ext <<'EOF'
subjectAltName = DNS:zbx-server.lab.local,DNS:zbx-server,IP:192.168.56.10
extendedKeyUsage = serverAuth,clientAuth
EOF
openssl x509 -req -in server.csr -CA rootCA.crt -CAkey rootCA.key -CAcreateserial \
  -out server.crt -days 825 -sha256 -extfile server.ext
```

Проверить SAN:

```bash
openssl x509 -in server.crt -noout -subject -issuer -dates -ext subjectAltName
```

### Шаг 4. Создать сертификат proxy

выпускаем отдельный сертификат proxy для mutual TLS между proxy и server.


```bash
openssl genrsa -out proxy.key 2048
openssl req -new -key proxy.key -out proxy.csr -subj "/C=RU/O=MT LAB/CN=proxy-lab-01"
cat > proxy.ext <<'EOF'
subjectAltName = DNS:zbx-proxy.lab.local,DNS:zbx-proxy,IP:192.168.56.20
extendedKeyUsage = serverAuth,clientAuth
EOF
openssl x509 -req -in proxy.csr -CA rootCA.crt -CAkey rootCA.key -CAcreateserial \
  -out proxy.crt -days 825 -sha256 -extfile proxy.ext
```

Проверить:

```bash
openssl x509 -in proxy.crt -noout -subject -issuer -dates -ext subjectAltName
```

## Часть 2. Установка сертификатов

### Шаг 5. Установить файлы на server

раскладываем server-сертификаты в системный каталог с правами, подходящими для Apache и Zabbix Server.


На `zbx-server`:

```bash
install -o root -g zabbix -m 0750 -d /etc/zabbix/ssl
cp ~/zabbix-pki/rootCA.crt /etc/zabbix/ssl/rootCA.crt
cp ~/zabbix-pki/server.crt /etc/zabbix/ssl/server.crt
cp ~/zabbix-pki/server.key /etc/zabbix/ssl/server.key
chown root:zabbix /etc/zabbix/ssl/*
chmod 0644 /etc/zabbix/ssl/rootCA.crt /etc/zabbix/ssl/server.crt
chmod 0640 /etc/zabbix/ssl/server.key
ls -l /etc/zabbix/ssl
```

### Шаг 6. Скопировать proxy certs на `zbx-proxy`

передаем proxy его сертификат, ключ и CA, чтобы он мог установить доверенное TLS-соединение с server.


С `zbx-server`:

```bash
scp ~/zabbix-pki/rootCA.crt ~/zabbix-pki/proxy.crt ~/zabbix-pki/proxy.key root@192.168.56.20:/tmp/
```

На `zbx-proxy`:

```bash
install -o root -g zabbix -m 0750 -d /etc/zabbix/ssl
cp /tmp/rootCA.crt /etc/zabbix/ssl/rootCA.crt
cp /tmp/proxy.crt /etc/zabbix/ssl/proxy.crt
cp /tmp/proxy.key /etc/zabbix/ssl/proxy.key
chown root:zabbix /etc/zabbix/ssl/*
chmod 0644 /etc/zabbix/ssl/rootCA.crt /etc/zabbix/ssl/proxy.crt
chmod 0640 /etc/zabbix/ssl/proxy.key
ls -l /etc/zabbix/ssl
```

## Часть 3. HTTPS frontend

### Шаг 7. Настроить Apache SSL

включаем HTTPS virtual host в Apache, чтобы frontend был доступен по защищенному каналу.


На `zbx-server`:

```bash
dnf install -y mod_ssl
cp files/zabbix-ssl.conf /etc/httpd/conf.d/zabbix-ssl.conf
```

Если не в каталоге лабораторной:

```bash
cp lab_repo/labs/02-1-tls/files/zabbix-ssl.conf /etc/httpd/conf.d/zabbix-ssl.conf
```

Проверить пути в файле:

```bash
grep -E 'SSLCertificate|ServerName' /etc/httpd/conf.d/zabbix-ssl.conf
```

### Шаг 8. Открыть firewall и перезапустить Apache

разрешаем сетевой трафик, который нужен компоненту лабораторной; закрытый firewall часто выглядит как ошибка приложения.


```bash
firewall-cmd --permanent --add-service=https
firewall-cmd --reload
apachectl configtest
systemctl restart httpd
systemctl status httpd --no-pager
```

### Шаг 9. Проверить HTTPS

проверяем TLS не только браузером, но и CLI: цепочку доверия, SAN, срок действия и HTTP-ответ.


На `zbx-server`:

```bash
curl --cacert /etc/zabbix/ssl/rootCA.crt -I https://zbx-server.lab.local/zabbix
openssl s_client -connect zbx-server.lab.local:443 -servername zbx-server.lab.local -CAfile /etc/zabbix/ssl/rootCA.crt </dev/null
```

Ожидаемый результат:

- HTTP response есть;
- certificate verify return code `0`;
- CN/SAN соответствует `zbx-server.lab.local`.

В браузере открыть:

```text
https://zbx-server.lab.local/zabbix
```

Если рабочая станция не доверяет CA, импортировать `rootCA.crt` в trust store браузера или принять предупреждение только для лаборатории.

## Часть 4. TLS server-proxy

Вариант в этой части использует сертификаты. Если нужно использовать pre-shared key вместо сертификатов между server и proxy, выполнить часть 5.

### Шаг 10. Настроить Zabbix Server TLS

указываем Zabbix Server, какие CA, certificate и private key использовать для TLS-соединений с proxy.


На `zbx-server` открыть:

```bash
vim /etc/zabbix/zabbix_server.conf
```

Добавить или изменить:

```ini
TLSCAFile=/etc/zabbix/ssl/rootCA.crt
TLSCertFile=/etc/zabbix/ssl/server.crt
TLSKeyFile=/etc/zabbix/ssl/server.key
```

Перезапустить позже после настройки UI и proxy.

### Шаг 11. Настроить Zabbix Proxy TLS

указываем Zabbix Proxy, каким сертификатом представляться server и какой CA использовать для проверки server certificate.


На `zbx-proxy` открыть:

```bash
vim /etc/zabbix/zabbix_proxy.conf
```

Добавить:

```ini
TLSConnect=cert
TLSAccept=cert
TLSCAFile=/etc/zabbix/ssl/rootCA.crt
TLSCertFile=/etc/zabbix/ssl/proxy.crt
TLSKeyFile=/etc/zabbix/ssl/proxy.key
TLSServerCertIssuer=Zabbix Lab Root CA
TLSServerCertSubject=zbx-server.lab.local
```

Пояснение:

- `TLSConnect=cert`: proxy подключается к server с certificate-based TLS;
- `TLSAccept=cert`: proxy принимает certificate-based входящие подключения, если они появятся;
- `TLSCAFile`: CA для проверки;
- `TLSCertFile`: certificate proxy;
- `TLSKeyFile`: private key proxy;
- `TLSServerCertSubject`: subject server certificate, проверка имени.

### Шаг 12. Настроить proxy encryption в UI

согласуем настройки шифрования в UI с конфигами server/proxy; Zabbix проверяет TLS policy на уровне объекта proxy.


В Zabbix UI открыть:

```text
Administration -> Proxies -> proxy-lab-01
```

Поля encryption:

- `Connections to proxy`: выбрать `Certificate`
- `Connections from proxy`: выбрать `Certificate`
- `Issuer`: `Zabbix Lab Root CA`
- `Subject`: `proxy-lab-01`

Если UI требует subject из сертификата proxy, проверить:

```bash
openssl x509 -in /etc/zabbix/ssl/proxy.crt -noout -subject
```

Сохранить:

```text
Update
```

### Шаг 13. Перезапустить server и proxy

применяем TLS-настройки и проверяем, что после перезапуска proxy снова выходит на связь.


На `zbx-server`:

```bash
systemctl restart zabbix-server
systemctl status zabbix-server --no-pager
tail -n 100 /var/log/zabbix/zabbix_server.log
```

На `zbx-proxy`:

```bash
systemctl restart zabbix-proxy
systemctl status zabbix-proxy --no-pager
tail -n 100 /var/log/zabbix/zabbix_proxy.log
```

Ожидаемый результат:

- proxy подключается;
- нет ошибок `TLS handshake`;
- нет ошибок `certificate verify failed`.

## Часть 5. Альтернативный вариант: PSK server-proxy

Этот вариант использовать вместо шагов 10-13 с certificate-based TLS для канала `zbx-server <-> zbx-proxy`.

Для active proxy PSK хранится:

- на `zbx-proxy` в файле `/etc/zabbix/ssl/proxy-lab-01.psk`;
- в Zabbix UI у объекта proxy `proxy-lab-01`, вкладка encryption.

В `zabbix_server.conf` PSK-файл для active proxy не добавляется.

### Шаг 14. Сгенерировать PSK на `zbx-proxy`

PSK должен быть случайной hex-строкой. В примере генерируется 256-bit ключ.

На `zbx-proxy`:

```bash
install -o root -g zabbix -m 0750 -d /etc/zabbix/ssl
openssl rand -hex 32 > /etc/zabbix/ssl/proxy-lab-01.psk
chown root:zabbix /etc/zabbix/ssl/proxy-lab-01.psk
chmod 0640 /etc/zabbix/ssl/proxy-lab-01.psk
cat /etc/zabbix/ssl/proxy-lab-01.psk
```

Записать значения:

```text
PSK identity: proxy-lab-01-psk
PSK value:
PSK file: /etc/zabbix/ssl/proxy-lab-01.psk
```

Проверить формат:

```bash
grep -Eq '^[0-9a-fA-F]{64}$' /etc/zabbix/ssl/proxy-lab-01.psk && echo OK
ls -l /etc/zabbix/ssl/proxy-lab-01.psk
```

Ожидаемый результат:

- `OK`;
- файл доступен группе `zabbix`;
- в файле только PSK value, без identity и без двоеточия.

### Шаг 15. Настроить `zabbix_proxy.conf` для PSK

На `zbx-proxy` открыть:

```bash
vim /etc/zabbix/zabbix_proxy.conf
```

Проверить, что базовые параметры proxy уже правильные:

```ini
Hostname=proxy-lab-01
Server=192.168.56.10
ProxyMode=0
```

`Server` заменить на IP вашего `zbx-server`, если стенд выдан с другим адресом.

Добавить PSK-параметры:

```ini
TLSConnect=psk
TLSPSKIdentity=proxy-lab-01-psk
TLSPSKFile=/etc/zabbix/ssl/proxy-lab-01.psk
```

Если раньше выполнялся вариант с сертификатами, закомментировать certificate-поля:

```ini
# TLSConnect=cert
# TLSAccept=cert
# TLSCAFile=/etc/zabbix/ssl/rootCA.crt
# TLSCertFile=/etc/zabbix/ssl/proxy.crt
# TLSKeyFile=/etc/zabbix/ssl/proxy.key
# TLSServerCertIssuer=Zabbix Lab Root CA
# TLSServerCertSubject=zbx-server.lab.local
```

Пример можно посмотреть в файле:

```bash
cat files/zabbix_proxy_psk.conf.lab.example
```

Если вы не в каталоге лабораторной:

```bash
cat lab_repo/labs/02-1-tls/files/zabbix_proxy_psk.conf.lab.example
```

Проверить итоговые параметры:

```bash
grep -E '^(Hostname|Server|ProxyMode|TLSConnect|TLSAccept|TLSPSKIdentity|TLSPSKFile|TLSCAFile|TLSCertFile|TLSKeyFile)=' /etc/zabbix/zabbix_proxy.conf
```

Ожидаемый результат для PSK:

```text
Hostname=proxy-lab-01
Server=192.168.56.10
ProxyMode=0
TLSConnect=psk
TLSPSKIdentity=proxy-lab-01-psk
TLSPSKFile=/etc/zabbix/ssl/proxy-lab-01.psk
```

### Шаг 16. Настроить encryption в Zabbix UI

В Zabbix UI открыть:

```text
Administration -> Proxies -> proxy-lab-01
```

Открыть вкладку или блок:

```text
Encryption
```

Поля для active proxy:

- `Connections from proxy`: выбрать `PSK`
- `PSK identity`: `proxy-lab-01-psk`
- `PSK`: вставить содержимое `/etc/zabbix/ssl/proxy-lab-01.psk`

Если в форме есть поле `Connections to proxy`, для active proxy его можно оставить без PSK, если server не подключается к proxy как к passive proxy. Если proxy используется как passive proxy, тогда выбрать `PSK` также для `Connections to proxy` и на proxy добавить `TLSAccept=psk`.

Сохранить:

```text
Update
```

### Шаг 17. Обновить config cache и перезапустить proxy

После изменения encryption-полей в UI сервер должен перечитать конфигурацию proxy из базы. Это убирает ожидание планового обновления cache и сразу применяет PSK-параметры.

На `zbx-server`:

```bash
zabbix_server -R config_cache_reload
tail -n 100 /var/log/zabbix/zabbix_server.log
```

Если runtime command недоступна, перезапустить server:

```bash
systemctl restart zabbix-server
systemctl status zabbix-server --no-pager
tail -n 100 /var/log/zabbix/zabbix_server.log
```

На `zbx-proxy`:

```bash
systemctl restart zabbix-proxy
systemctl status zabbix-proxy --no-pager
tail -n 100 /var/log/zabbix/zabbix_proxy.log
```

Повторно проверить лог на `zbx-server`:

```bash
tail -n 100 /var/log/zabbix/zabbix_server.log
```

Ожидаемый результат:

- proxy подключается к server;
- нет ошибок `TLS handshake`;
- нет ошибок `invalid PSK identity`;
- нет ошибок `invalid PSK`;
- `Last seen` у proxy обновляется.

### Шаг 18. Диагностика PSK

На `zbx-proxy` проверить:

```bash
cat /etc/zabbix/ssl/proxy-lab-01.psk
grep -E '^(TLSConnect|TLSPSKIdentity|TLSPSKFile)=' /etc/zabbix/zabbix_proxy.conf
ls -l /etc/zabbix/ssl/proxy-lab-01.psk
```

В Zabbix UI проверить:

```text
Administration -> Proxies -> proxy-lab-01 -> Encryption
```

Должно совпадать:

```text
TLSPSKIdentity в proxy config = PSK identity в UI
PSK value в файле proxy = PSK value в UI
```

Типовые ошибки:

- в UI вставили identity вместо PSK value;
- в PSK-файле есть `identity:value`, а должен быть только `value`;
- PSK value содержит пробелы или переносы внутри строки;
- `Hostname` в proxy config не совпадает с proxy name в UI;
- proxy не получил обновленную конфигурацию после изменения UI;
- `Server=<IP_ZBX_SERVER>` указывает не на тот server.

## Итоговый отчет

```text
CA subject:
Frontend URL:
Frontend cert SAN:
Proxy cert subject:
Server config TLS fields:
Proxy config TLS fields:
UI encryption fields:
PSK identity:
PSK file:
PSK mode used: yes/no
HTTPS check:
Proxy Last seen after TLS:
Errors:
Conclusion:
```
