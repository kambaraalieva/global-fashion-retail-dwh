-- ---------------------------------------------------------------------------
-- Master procedure — full BL_3NF load in FK-safe order.
-- ---------------------------------------------------------------------------

CREATE OR REPLACE PROCEDURE bl_cl.p_load_bl_3nf()
LANGUAGE plpgsql
AS $$
BEGIN
    CALL bl_cl.p_load_lkp_product_categories();
    CALL bl_cl.p_load_lkp_product_subcategories();
    CALL bl_cl.p_load_lkp_products();
    CALL bl_cl.p_load_lkp_dates();

    CALL bl_cl.p_load_ce_product_categories();
    CALL bl_cl.p_load_ce_product_subcategories();
    CALL bl_cl.p_load_ce_products();
    CALL bl_cl.p_load_ce_dates();

    CALL bl_cl.p_load_ce_stores();
    CALL bl_cl.p_load_ce_customers();
    CALL bl_cl.p_load_ce_employees_scd();

    CALL bl_cl.p_log_insert('bl_cl.p_load_bl_3nf', NULL, 0, 'SUCCESS',
                            'All BL_3NF dimension loads completed.');
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_bl_3nf', NULL, 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
-- LKP_COUNTRIES — reconciles country name spellings across both sources
-- (e.g. '中国'/'España'/'Deutschland' -> 'China'/'Spain'/'Germany').
-- Follows the same lookup pattern as lkp_product_categories etc., rather
-- than the previous hardcoded CASE embedded directly in the staging script.;
