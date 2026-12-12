TRUNCATE bl_cl.mta_test_queries CASCADE;

-- Test group 1: no duplicates (requirement #9, group 1).;


-- Test group 1: no duplicates (requirement #9, group 1).

INSERT INTO bl_cl.mta_test_queries (test_name, test_sql, expected_value) VALUES
('no_duplicates_ce_sales',
 $$SELECT COUNT(*) FROM (
     SELECT source_system, source_entity, source_id
     FROM bl_3nf.ce_sales GROUP BY 1,2,3 HAVING COUNT(*) > 1
   ) x$$, 0),

('no_duplicates_fct_sales_dd',
 $$SELECT COUNT(*) FROM (
     SELECT source_system, sale_src_id, event_dt
     FROM bl_dm.fct_sales_dd GROUP BY 1,2,3 HAVING COUNT(*) > 1
   ) x$$, 0),

('no_duplicates_ce_customers',
 $$SELECT COUNT(*) FROM (
     SELECT source_system, customer_src_id
     FROM bl_3nf.ce_customers GROUP BY 1,2 HAVING COUNT(*) > 1
   ) x$$, 0),

('no_duplicates_ce_products',
 $$SELECT COUNT(*) FROM (
     SELECT source_system, product_src_id
     FROM bl_3nf.ce_products GROUP BY 1,2 HAVING COUNT(*) > 1
   ) x$$, 0),

('no_duplicates_ce_stores',
 $$SELECT COUNT(*) FROM (
     SELECT source_system, store_src_id
     FROM bl_3nf.ce_stores GROUP BY 1,2 HAVING COUNT(*) > 1
   ) x$$, 0),

('no_duplicate_active_scd2_employees',
 $$SELECT COUNT(*) FROM (
     SELECT source_system, employee_src_id
     FROM bl_3nf.ce_employees_scd WHERE is_active = 'Y'
     GROUP BY 1,2 HAVING COUNT(*) > 1
   ) x$$, 0);

-- Test group 2: every SA-layer row is represented in the business layer
-- (requirement #9, group 2), excluding rows that are documented as
-- intentionally skipped (NULL invoice_id/line_number).;


-- Test group 2: every SA-layer row is represented in the business layer
-- (requirement #9, group 2), excluding rows that are documented as
-- intentionally skipped (NULL invoice_id/line_number).

INSERT INTO bl_cl.mta_test_queries (test_name, test_sql, expected_value) VALUES
('completeness_us_sales_to_ce_sales',
 $$SELECT COUNT(*) FROM (
     SELECT DISTINCT invoice_id, line_number, product_id, transaction_date
     FROM sa_us_sales.src_us_sales
     WHERE invoice_id IS NOT NULL AND line_number IS NOT NULL
   ) s
   WHERE NOT EXISTS (
     SELECT 1 FROM bl_3nf.ce_sales f
     WHERE f.source_system = 'sa_us_sales'
       AND f.source_id = (s.invoice_id || '-' || s.line_number || '-' ||
                           s.product_id || '-' ||
                           to_char(s.transaction_date::timestamp, 'YYYYMMDD'))
   )$$, 0),

('completeness_intl_sales_to_ce_sales',
 $$SELECT COUNT(*) FROM (
     SELECT DISTINCT invoice_id, line_number, product_id, transaction_date
     FROM sa_intl_sales.src_intl_sales
     WHERE invoice_id IS NOT NULL AND line_number IS NOT NULL
   ) s
   WHERE NOT EXISTS (
     SELECT 1 FROM bl_3nf.ce_sales f
     WHERE f.source_system = 'sa_intl_sales'
       AND f.source_id = (s.invoice_id || '-' || s.line_number || '-' ||
                           s.product_id || '-' ||
                           to_char(s.transaction_date::timestamp, 'YYYYMMDD'))
   )$$, 0);


-- Test runner: reads every active test row-by-row (cursor), executes its
-- SQL dynamically (EXECUTE) into a single value, compares to expected,
-- and logs the outcome. Meets requirement #10 (cursor + EXECUTE) and the
-- optional monitoring requirement at the same time.;
