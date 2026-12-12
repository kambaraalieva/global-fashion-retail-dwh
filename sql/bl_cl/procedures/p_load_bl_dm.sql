-- Master: load all dimensions (dates first - no dependency; stores before
-- employees for FK)

CREATE OR REPLACE PROCEDURE bl_cl.p_load_bl_dm()
LANGUAGE plpgsql
AS $$
BEGIN
    CALL bl_cl.p_load_dim_dates();
    CALL bl_cl.p_load_dim_customers();
    CALL bl_cl.p_load_dim_products();
    CALL bl_cl.p_load_dim_stores();
    CALL bl_cl.p_load_dim_employees_scd();

    CALL bl_cl.p_log_insert('bl_cl.p_load_bl_dm', NULL, 0, 'SUCCESS',
                            'All BL_DM dimension loads completed.');
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_bl_dm', NULL, 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
