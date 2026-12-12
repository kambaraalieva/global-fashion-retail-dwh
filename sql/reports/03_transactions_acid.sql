-- =====================================================================
-- 03_transactions_acid.sql  -  Labs 11, 16
-- Basic data operations (INSERT / UPDATE / DELETE) inside transactions,
-- showing ACID behaviour on the real DM tables. Everything is rolled
-- back at the end, so the warehouse is left unchanged.
-- Run in psql (it continues past the intentional error):
--     psql -d gfr_dwh -f 03_transactions_acid.sql
-- =====================================================================

\echo '=== A - Atomicity: all statements succeed together or not at all'
BEGIN;
    -- Lab 11: INSERT
    INSERT INTO bl_dm.dim_stores
        (store_src_id, store_name, store_city, store_country, store_zip_code,
         store_latitude, store_longitude, store_num_employees,
         insert_dt, update_dt, source_system, source_entity)
    VALUES ('DEMO-1', 'Store Demo', 'Bishkek', 'Kyrgyzstan', '720000',
            42.87, 74.59, 8, current_date, current_date, 'demo', 'demo');

    -- Lab 11: UPDATE
    UPDATE bl_dm.dim_stores
       SET store_num_employees = 12, update_dt = current_date
     WHERE store_src_id = 'DEMO-1';

    SELECT store_name, store_num_employees FROM bl_dm.dim_stores WHERE store_src_id = 'DEMO-1';

    -- Lab 11: DELETE
    DELETE FROM bl_dm.dim_stores WHERE store_src_id = 'DEMO-1';
ROLLBACK;
SELECT COUNT(*) AS demo_rows_after_rollback FROM bl_dm.dim_stores WHERE store_src_id = 'DEMO-1';  -- 0


\echo '=== C - Consistency: a foreign-key violation is rejected, a SAVEPOINT keeps earlier work'
BEGIN;
    UPDATE bl_dm.dim_stores SET store_num_employees = store_num_employees + 1
     WHERE store_surr_id = (SELECT MIN(store_surr_id) FROM bl_dm.dim_stores WHERE store_surr_id > 0);

    SAVEPOINT before_bad_insert;

    -- customer 999999999 does not exist -> FK fk_fct_customer fails (intended error)
    INSERT INTO bl_dm.fct_sales_dd
        (event_dt, customer_surr_id, product_surr_id, store_surr_id, employee_surr_id,
         sale_src_id, insert_dt, update_dt, source_system, source_entity)
    SELECT MIN(event_dt), 999999999, -1, -1, -1, 'BAD-ROW', current_date, current_date, 'demo', 'demo'
    FROM bl_dm.fct_sales_dd;

    ROLLBACK TO SAVEPOINT before_bad_insert;   -- undo only the failed part

    SELECT 'store update still pending inside the transaction' AS status;
ROLLBACK;                                      -- leave the DWH unchanged


\echo '=== I - Isolation: the transaction level used by the ETL'
SHOW transaction_isolation;   -- READ COMMITTED: readers never see half-finished loads

\echo '=== D - Durability: committed data survives a crash, guaranteed by the WAL'
SHOW wal_level;
SHOW synchronous_commit;

\echo '=== The ETL itself is transactional:'
\echo '    every p_load_* procedure has EXCEPTION -> log -> RAISE, so a failing step'
\echo '    rolls back its own changes; p_run_all_tests wraps each test in its own'
\echo '    BEGIN ... EXCEPTION block (an implicit savepoint), so one bad test cannot'
\echo '    abort the rest.'
