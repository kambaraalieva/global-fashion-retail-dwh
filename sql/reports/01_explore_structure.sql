-- =====================================================================
-- 01_explore_structure.sql  -  Labs 3, 5, 10
-- Inspect the warehouse with psql meta-commands and the system catalog.
-- Run in psql:  psql -d gfr_dwh -f 01_explore_structure.sql
-- =====================================================================

\echo '--- Lab 3/5: connection, databases, schemas'
\conninfo
\l
\dn

\echo '--- Lab 10: tables in each layer'
\dt bl_3nf.*
\dt bl_dm.*

\echo '--- Lab 10: structure of the fact table (columns, keys, partitions)'
\d+ bl_dm.fct_sales_dd

\echo '--- Lab 10: columns and data types via information_schema'
SELECT table_name, column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_schema = 'bl_dm' AND table_name = 'dim_stores'
ORDER BY ordinal_position;

\echo '--- Lab 6/7/8: every PK, FK, UNIQUE and CHECK constraint in the DWH'
SELECT n.nspname AS schema_name,
       c.conrelid::regclass AS table_name,
       c.conname,
       CASE c.contype WHEN 'p' THEN 'PRIMARY KEY' WHEN 'f' THEN 'FOREIGN KEY'
                      WHEN 'u' THEN 'UNIQUE'      WHEN 'c' THEN 'CHECK' END AS constraint_type,
       pg_get_constraintdef(c.oid) AS definition
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname IN ('bl_3nf', 'bl_dm')
  AND c.contype IN ('p', 'f', 'u', 'c')
ORDER BY 1, 2::text, 4;

\echo '--- Lab 10: partitions of fct_sales_dd and their row counts'
SELECT c.relname AS partition_name,
       pg_get_expr(c.relpartbound, c.oid) AS bounds,
       c.reltuples::BIGINT AS approx_rows
FROM pg_inherits i
JOIN pg_class c ON c.oid = i.inhrelid
WHERE i.inhparent = 'bl_dm.fct_sales_dd'::regclass
ORDER BY c.relname;

\echo '--- Lab 10: size of every table'
SELECT schemaname, relname, n_live_tup AS rows,
       pg_size_pretty(pg_total_relation_size(relid)) AS total_size
FROM pg_stat_user_tables
WHERE schemaname IN ('sa_us_sales', 'sa_intl_sales', 'bl_3nf', 'bl_dm')
ORDER BY pg_total_relation_size(relid) DESC;
