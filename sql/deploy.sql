-- =====================================================================
-- deploy.sql  -  builds the whole Global Fashion Retail DWH from scratch.
--
-- Run from the sql/ folder:
--     cd sql
--     psql -d <your_db> -v ON_ERROR_STOP=1 -f deploy.sql
-- then load data:
--     psql -d <your_db> -c "CALL bl_cl.p_load_all();"
--
-- WARNING: steps 1 and 3 DROP and recreate the sa_*, bl_3nf and bl_cl
-- schemas. Run it on an empty database, not on one with data you need.
-- =====================================================================
\set ON_ERROR_STOP on
\echo '== 1. Extensions, file server, staging schemas'
\ir 00_setup/extensions_and_servers.sql
\ir 00_setup/schema_sa_us_sales.sql
\ir 00_setup/schema_sa_intl_sales.sql

\echo '== 2. Staging tables (EXT = CSV via file_fdw, SRC = deduplicated copy)'
\ir sa_us_sales/tables/ext_us_sales.sql
\ir sa_us_sales/tables/src_us_sales.sql
\ir sa_intl_sales/tables/ext_intl_sales.sql
\ir sa_intl_sales/tables/src_intl_sales.sql

\echo '== 3. BL_3NF layer (+ bl_cl lookup tables)'
\ir bl_3nf/ddl_bl_3nf.sql
\ir 00_setup/schema_bl_cl.sql

\echo '== 4. BL_DM layer'
\ir bl_dm/tables/ddl_bl_dm.sql
\ir bl_dm/tables/dim_dates.sql
\ir bl_dm/tables/fct_sales_dd.sql
\ir bl_dm/tables/ix_fct_sales_dd.sql
\ir bl_dm/tables/mv_sales_monthly.sql
\ir bl_dm/tables/uq_mv_sales_monthly.sql

\echo '== 5. SCD2 timestamp fix (needs both employee tables to exist)'
\ir 00_setup/fix_scd2_timestamp_columns.sql

\echo '== 6. BL_CL: metadata, logging, test tables'
\ir bl_cl/tables/lkp_countries.sql
\ir bl_cl/tables/mta_process_log.sql
\ir bl_cl/tables/ix_mta_process_log_proc.sql
\ir bl_cl/tables/mta_test_queries.sql
\ir bl_cl/tables/mta_test_results.sql
\ir bl_cl/tables/mta_test_queries_seed_data.sql
\ir bl_cl/types/t_dim_customer_rec.sql

\echo '== 7. BL_CL: functions'
\ir bl_cl/functions/f_src_customers.sql
\ir bl_cl/functions/f_src_employees.sql

\echo '== 8. BL_CL: procedures'
\ir bl_cl/procedures/p_log_insert.sql
\ir bl_cl/procedures/p_seed_default_rows.sql
\ir bl_cl/procedures/p_load_lkp_countries.sql
\ir bl_cl/procedures/p_load_staging.sql
\ir bl_cl/procedures/p_load_lkp_product_categories.sql
\ir bl_cl/procedures/p_load_lkp_product_subcategories.sql
\ir bl_cl/procedures/p_load_lkp_products.sql
\ir bl_cl/procedures/p_load_lkp_dates.sql
\ir bl_cl/procedures/p_load_ce_product_categories.sql
\ir bl_cl/procedures/p_load_ce_product_subcategories.sql
\ir bl_cl/procedures/p_load_ce_products.sql
\ir bl_cl/procedures/p_load_ce_dates.sql
\ir bl_cl/procedures/p_load_ce_stores.sql
\ir bl_cl/procedures/p_load_ce_customers.sql
\ir bl_cl/procedures/p_load_ce_employees_scd.sql
\ir bl_cl/procedures/p_load_ce_sales.sql
\ir bl_cl/procedures/p_load_dim_dates.sql
\ir bl_cl/procedures/p_load_dim_customers.sql
\ir bl_cl/procedures/p_load_dim_products.sql
\ir bl_cl/procedures/p_load_dim_stores.sql
\ir bl_cl/procedures/p_load_dim_employees_scd.sql
\ir bl_cl/procedures/p_load_fct_sales_month.sql
\ir bl_cl/procedures/p_load_fct_sales_window.sql
\ir bl_cl/procedures/p_refresh_mv_sales_monthly.sql
\ir bl_cl/procedures/p_load_bl_3nf.sql
\ir bl_cl/procedures/p_load_bl_dm.sql
\ir bl_cl/procedures/p_load_facts.sql
\ir bl_cl/procedures/p_run_all_tests.sql
\ir bl_cl/procedures/p_load_all.sql

\echo '== 9. Privileges'
\ir bl_cl/roles/grants.sql

\echo '== Deploy finished. Next: CALL bl_cl.p_load_all();'
