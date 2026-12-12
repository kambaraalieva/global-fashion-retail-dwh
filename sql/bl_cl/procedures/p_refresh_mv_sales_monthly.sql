-- Refresh procedure (CONCURRENTLY needs the unique index above).

CREATE OR REPLACE PROCEDURE bl_cl.p_refresh_mv_sales_monthly()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    REFRESH MATERIALIZED VIEW bl_dm.mv_sales_monthly;
    SELECT COUNT(*) INTO v_rows FROM bl_dm.mv_sales_monthly;

    CALL bl_cl.p_log_insert('bl_cl.p_refresh_mv_sales_monthly',
                            'bl_dm.mv_sales_monthly', v_rows, 'SUCCESS',
                            format('Materialized view refreshed, %s rows.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_refresh_mv_sales_monthly',
                                'bl_dm.mv_sales_monthly', 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
