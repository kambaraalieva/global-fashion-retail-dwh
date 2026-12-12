-- Seeds the -1 "unresolved" placeholder row in every dimension, both layers.
-- These rows are what every fact/dimension load falls back to via COALESCE(-1)
-- when a lookup doesn't resolve. They were originally created once by hand in
-- the initial DDL script, not by any ongoing load procedure - so a TRUNCATE of
-- these tables silently breaks every FK that depends on them. This procedure
-- makes that seed step repeatable and idempotent (ON CONFLICT DO NOTHING),
-- and is called first in p_load_all() so a full reset never loses it again.
--
-- Column-level defaults already cover most fields ('n. a.' text, -1 numeric -
-- including cross-references like ce_products.subcategory_id and
-- dim_employees_scd.store_surr_id, which already default to -1 and so line up
-- with the rows inserted here). Only PK and the columns with no default
-- (source triplet, insert/update dates, SCD2 validity dates) need explicit
-- values below.


CREATE OR REPLACE PROCEDURE bl_cl.p_seed_default_rows()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    INSERT INTO bl_3nf.ce_customers
        (customer_id, customer_src_id, source_system, source_entity, source_id, insert_dt, update_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', '-1', DATE '1900-01-01', DATE '1900-01-01')
    ON CONFLICT (customer_id) DO NOTHING;

    INSERT INTO bl_3nf.ce_product_categories
        (category_id, category_src_id, source_system, source_entity, source_id, insert_dt, update_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', '-1', DATE '1900-01-01', DATE '1900-01-01')
    ON CONFLICT (category_id) DO NOTHING;

    INSERT INTO bl_3nf.ce_product_subcategories
        (subcategory_id, subcategory_src_id, source_system, source_entity, source_id, insert_dt, update_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', '-1', DATE '1900-01-01', DATE '1900-01-01')
    ON CONFLICT (subcategory_id) DO NOTHING;

    INSERT INTO bl_3nf.ce_products
        (product_id, product_src_id, source_system, source_entity, source_id, insert_dt, update_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', '-1', DATE '1900-01-01', DATE '1900-01-01')
    ON CONFLICT (product_id) DO NOTHING;

    INSERT INTO bl_3nf.ce_stores
        (store_id, store_src_id, source_system, source_entity, source_id, insert_dt, update_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', '-1', DATE '1900-01-01', DATE '1900-01-01')
    ON CONFLICT (store_id) DO NOTHING;

    -- Employees: emp_store_id defaults to -1, matching the ce_stores row above.
    -- The real load procedure already excludes employee_id = -1 explicitly
    -- (see p_load_ce_employees_scd), confirming this row's presence is assumed.
    INSERT INTO bl_3nf.ce_employees_scd
        (employee_id, employee_src_id, source_system, source_entity, source_id,
         start_dt, end_dt, is_active, insert_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', '-1', DATE '1900-01-01', DATE '9999-12-31', 'Y', DATE '1900-01-01')
    ON CONFLICT (employee_id) DO NOTHING;

    -- DM layer - excluded from the ETL by design (WHERE ... <> -1 in every
    -- p_load_dim_* procedure), so needs the same one-time seed as 3NF.
    INSERT INTO bl_dm.dim_customers
        (customer_surr_id, customer_src_id, source_system, source_entity, insert_dt, update_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', DATE '1900-01-01', DATE '1900-01-01')
    ON CONFLICT (customer_surr_id) DO NOTHING;

    INSERT INTO bl_dm.dim_products
        (product_surr_id, product_src_id, source_system, source_entity, insert_dt, update_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', DATE '1900-01-01', DATE '1900-01-01')
    ON CONFLICT (product_surr_id) DO NOTHING;

    INSERT INTO bl_dm.dim_stores
        (store_surr_id, store_src_id, source_system, source_entity, insert_dt, update_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', DATE '1900-01-01', DATE '1900-01-01')
    ON CONFLICT (store_surr_id) DO NOTHING;

    INSERT INTO bl_dm.dim_employees_scd
        (employee_surr_id, employee_src_id, source_system, source_entity,
         start_dt, end_dt, is_active, insert_dt)
    VALUES (-1, '-1', 'n. a.', 'n. a.', DATE '1900-01-01', DATE '9999-12-31', 'Y', DATE '1900-01-01')
    ON CONFLICT (employee_surr_id) DO NOTHING;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_seed_default_rows', NULL, v_rows, 'SUCCESS',
                            'Default -1 rows seeded (or already present) in every dimension.');
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_seed_default_rows', NULL, 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
