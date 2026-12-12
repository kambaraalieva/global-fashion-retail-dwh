-- BL_CL is where the loading code lives, so it needs to read the source schemas
-- and read/write BL_3NF. Granted to the current user (the schema owner running
-- this script); replace current_user with a dedicated role if your setup uses one.

GRANT USAGE ON SCHEMA sa_us_sales, sa_intl_sales, bl_3nf, bl_cl TO current_user;


GRANT SELECT ON ALL TABLES IN SCHEMA sa_us_sales, sa_intl_sales TO current_user;


GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA bl_3nf TO current_user;


GRANT SELECT, INSERT, UPDATE, DELETE, TRUNCATE ON ALL TABLES IN SCHEMA bl_cl TO current_user;


GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA bl_3nf TO current_user;


-- ---------------------------------------------------------------------------
-- Logging
-- ---------------------------------------------------------------------------;


-- Task 8 - Loading DM dimensions (BL_3NF -> BL_DM).
-- dim_dates is generated directly via its own procedure (calendar dimension,
-- not source-derived). fct_sales_dd out of scope.

-- Privileges

GRANT USAGE ON SCHEMA bl_3nf, bl_dm, bl_cl TO current_user;


GRANT SELECT ON ALL TABLES IN SCHEMA bl_3nf TO current_user;


GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA bl_dm TO current_user;


GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA bl_dm TO current_user;

-- Composite type for the customer row;


-- Task 9 - Loading fact tables (3NF incremental + DM partitioned).
-- Grain: invoice line item. sale_src_id = invoice_id-line_number.
-- ce_sales loaded incrementally; fct_sales_dd loaded via ATTACH PARTITION
-- for a rolling window. Run after Tasks 7-8.


-- Privileges

GRANT USAGE ON SCHEMA bl_3nf, bl_dm, bl_cl TO current_user;


GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA bl_3nf, bl_dm TO current_user;


GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA bl_3nf, bl_dm TO current_user;


-- Rebuild fct_sales_dd as PARTITIONED (was plain). PK must include the
-- partition key -> (source_system, sale_src_id, event_dt). 4 FKs recreated.
-- Create the partitioned fact table only if it does not exist, so a rerun in a
-- deployment does not drop loaded data. To rebuild deliberately, drop it manually.;
