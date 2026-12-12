-- =====================================================================
-- 04_import_export.sql  -  Lab 17 (import / export)
-- Import: the staging layer reads the source CSVs through file_fdw
--         (see sql/sa_*/tables/ext_*.sql) - no manual COPY needed.
-- Export: \copy writes query results to CSV files on the client machine.
-- Run from the repo root:  psql -d gfr_dwh -f sql/reports/04_import_export.sql
-- =====================================================================

\echo '--- Import check: rows visible through the file_fdw foreign tables'
SELECT 'US'   AS source, COUNT(*) AS csv_rows FROM sa_us_sales.ext_us_sales
UNION ALL
SELECT 'INTL', COUNT(*) FROM sa_intl_sales.ext_intl_sales;

\echo '--- Export 1: monthly sales summary for BI tools'
\copy (SELECT * FROM bl_dm.mv_sales_monthly ORDER BY sales_month, store_country, prod_category_name) TO 'export_mv_sales_monthly.csv' WITH (FORMAT csv, HEADER true)

\echo '--- Export 2: data quality test results'
\copy (SELECT test_name, actual_value, expected_value, passed, run_datetime FROM bl_cl.mta_test_results ORDER BY result_id) TO 'export_test_results.csv' WITH (FORMAT csv, HEADER true)

\echo '--- Import back: load the exported summary into a scratch table to prove the round trip'
CREATE TEMP TABLE tmp_mv_import (LIKE bl_dm.mv_sales_monthly);
\copy tmp_mv_import FROM 'export_mv_sales_monthly.csv' WITH (FORMAT csv, HEADER true)
SELECT (SELECT COUNT(*) FROM tmp_mv_import)         AS imported_rows,
       (SELECT COUNT(*) FROM bl_dm.mv_sales_monthly) AS source_rows;
