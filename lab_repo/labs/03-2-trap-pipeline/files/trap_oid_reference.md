# Trap OID reference

| Scenario | Trap OID | Description |
| --- | --- | --- |
| `linkDown` | `1.3.6.1.6.3.1.1.5.3` | Standard notification that an interface changed to down |
| `powerLost` | `1.3.6.1.4.1.8072.9999.1` | Lab enterprise trap for UPS power loss |
| `tempHigh` | `1.3.6.1.4.1.8072.9999.2` | Lab enterprise trap for high temperature |

## linkDown varbinds

| OID | MIB name | Meaning |
| --- | --- | --- |
| `1.3.6.1.2.1.2.2.1.1.2` | `IF-MIB::ifIndex.2` | Interface index |
| `1.3.6.1.2.1.2.2.1.2.2` | `IF-MIB::ifDescr.2` | Interface description |
| `1.3.6.1.2.1.2.2.1.8.2` | `IF-MIB::ifOperStatus.2` | Operational status |

## Lab enterprise varbinds

These are training OID values under Net-SNMP enterprise branch `1.3.6.1.4.1.8072.9999`.

| OID prefix | Meaning |
| --- | --- |
| `1.3.6.1.4.1.8072.9999.1.*` | UPS/power event fields |
| `1.3.6.1.4.1.8072.9999.2.*` | Sensor/temperature event fields |
