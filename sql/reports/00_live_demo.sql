-- =====================================================================
-- 00_live_demo.sql  -  end-to-end walkthrough of the warehouse
-- Each step is an independent query and can be executed separately.
-- =====================================================================


-- STEP 1. Row counts per layer
SELECT 'sa: US source rows'        AS layer_table, COUNT(*) AS row_count FROM sa_us_sales.src_us_sales
UNION ALL SELECT 'sa: INTL source rows',      COUNT(*) FROM sa_intl_sales.src_intl_sales
UNION ALL SELECT '3nf: ce_sales (full history)', COUNT(*) FROM bl_3nf.ce_sales
UNION ALL SELECT '3nf: ce_customers',        COUNT(*) FROM bl_3nf.ce_customers
UNION ALL SELECT '3nf: ce_employees_scd',    COUNT(*) FROM bl_3nf.ce_employees_scd
UNION ALL SELECT 'dm: fct_sales_dd (3-month window)', COUNT(*) FROM bl_dm.fct_sales_dd
UNION ALL SELECT 'dm: dim_customers',        COUNT(*) FROM bl_dm.dim_customers;


-- STEP 2. Full pipeline in one call:
--         staging -> 3NF -> DM -> partitions -> materialized view -> tests.
--         Re-running STEP 1 afterwards returns identical counts (restartable).
CALL bl_cl.p_load_all();


-- STEP 3. Process log of the latest run
SELECT log_datetime, procedure_name, rows_affected, log_status, log_message
FROM bl_cl.mta_process_log
ORDER BY log_id DESC
LIMIT 15;


-- STEP 4. Data quality test results
SELECT test_name, actual_value, expected_value, passed
FROM bl_cl.mta_test_results
ORDER BY result_id;


-- STEP 5. SCD2 history for employees with more than one version
SELECT employee_src_id, emp_name, emp_position, emp_department,
       start_dt, end_dt, is_active
FROM bl_3nf.ce_employees_scd
WHERE (source_system, employee_src_id) IN (
        SELECT source_system, employee_src_id
        FROM bl_3nf.ce_employees_scd
        GROUP BY source_system, employee_src_id
        HAVING COUNT(*) > 1
        LIMIT 2)
ORDER BY employee_src_id, start_dt;


-- STEP 6. Monthly partitions of the fact table
SELECT c.relname                          AS partition_name,
       pg_get_expr(c.relpartbound, c.oid) AS date_range,
       (SELECT COUNT(*) FROM bl_dm.fct_sales_dd f
         WHERE f.tableoid = c.oid)        AS row_count
FROM pg_inherits i
JOIN pg_class c ON c.oid = i.inhrelid
WHERE i.inhparent = 'bl_dm.fct_sales_dd'::regclass
ORDER BY c.relname;


-- STEP 7. Net sales and margin by market and price tier
SELECT s.store_country,
       p.prod_price_tier,
       ROUND(SUM(f.fct_net_sales_amt)::numeric, 0) AS net_sales,
       ROUND(AVG(f.fct_margin_pct)::numeric, 1)    AS avg_margin_pct
FROM bl_dm.fct_sales_dd f
JOIN bl_dm.dim_products p ON p.product_surr_id = f.product_surr_id
JOIN bl_dm.dim_stores   s ON s.store_surr_id   = f.store_surr_id
WHERE p.prod_price_tier <> 'n.a.'
GROUP BY s.store_country, p.prod_price_tier
ORDER BY s.store_country, p.prod_price_tier;
