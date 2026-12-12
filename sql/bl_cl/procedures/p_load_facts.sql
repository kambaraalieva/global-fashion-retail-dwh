-- Master - 3NF fact (all data) then DM rolling window (2-3 months).

CREATE OR REPLACE PROCEDURE bl_cl.p_load_facts(p_end_month DATE DEFAULT DATE '2025-03-01', p_months INT DEFAULT 3)
LANGUAGE plpgsql
AS $$
BEGIN
    CALL bl_cl.p_load_ce_sales();
    CALL bl_cl.p_load_fct_sales_window(p_end_month, p_months);
    CALL bl_cl.p_refresh_mv_sales_monthly();

    CALL bl_cl.p_log_insert('bl_cl.p_load_facts', NULL, 0, 'SUCCESS',
                            'Fact load (3NF incremental + DM rolling window) completed.');
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_facts', NULL, 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Materialized view - monthly sales summary for reporting, built on the DM fact.
-- Refreshed by its own procedure after the fact load.;
