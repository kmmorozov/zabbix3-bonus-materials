# Команды SNMPv3 для лабораторной 03-1

Перед выполнением замените `192.168.56.40` на IP вашего `snmp-emul`, если преподаватель выдал другой адрес.

## System tree

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.1
```

## Scalar checks

```bash
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.1.5.0
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.1.1.0
snmpget -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.1.3.0
```

## IF-MIB walk

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 IF-MIB::ifDescr
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 IF-MIB::ifName
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 IF-MIB::ifOperStatus
```

## Numeric IF-MIB walk

```bash
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.2.2.1.2
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.31.1.1.1.1
snmpwalk -v3 -l authPriv -u zbxsnmp -a SHA -A 'AuthPass123!' -x AES -X 'PrivPass123!' 192.168.56.40 1.3.6.1.2.1.2.2.1.8
```

## MIB translation

```bash
snmptranslate -On SNMPv2-MIB::sysName.0
snmptranslate -On IF-MIB::ifDescr
snmptranslate -On IF-MIB::ifHCInOctets
snmptranslate -Td IF-MIB::ifOperStatus
```
