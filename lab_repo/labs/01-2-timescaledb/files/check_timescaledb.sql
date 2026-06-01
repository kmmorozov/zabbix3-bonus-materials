-- TimescaleDB verification queries for laboratory 01-2.
-- Run inside the Zabbix PostgreSQL database after enabling TimescaleDB.
-- Example:
-- PGPASSWORD='zabbix_lab_2026' psql -h 127.0.0.1 -U zabbix -d zabbix -f check_timescaledb.sql

-- Shows installed TimescaleDB extension version.
SELECT extname, extversion
FROM pg_extension
WHERE extname = 'timescaledb';

-- Lists hypertables created by the Zabbix TimescaleDB schema.
SELECT hypertable_schema, hypertable_name
FROM timescaledb_information.hypertables
ORDER BY hypertable_schema, hypertable_name;

-- Compact success check: value must be greater than zero.
SELECT count(*) AS hypertables_count
FROM timescaledb_information.hypertables;
