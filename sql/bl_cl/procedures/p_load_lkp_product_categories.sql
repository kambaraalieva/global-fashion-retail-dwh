-- ---------------------------------------------------------------------------
-- BL_CL lookups — cross-source merge of conformed dimensions.
-- TRUNCATE + INSERT: a lookup is a snapshot of current source state.
-- Contents identical every run; rows_affected stays constant.
-- ---------------------------------------------------------------------------


CREATE OR REPLACE PROCEDURE bl_cl.p_load_lkp_product_categories()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    TRUNCATE bl_cl.lkp_product_categories;

    INSERT INTO bl_cl.lkp_product_categories (prod_category, src_system, src_entity)
    SELECT DISTINCT ON (prod_category) prod_category, src_system, src_entity
    FROM (
        SELECT prod_category, 'sa_us_sales' AS src_system, 'src_us_sales' AS src_entity
        FROM sa_us_sales.src_us_sales
        WHERE prod_category IS NOT NULL AND prod_category <> ''
        UNION ALL
        SELECT prod_category, 'sa_intl_sales', 'src_intl_sales'
        FROM sa_intl_sales.src_intl_sales
        WHERE prod_category IS NOT NULL AND prod_category <> ''
    ) both_sources
    ORDER BY prod_category, src_system;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_product_categories',
                            'bl_cl.lkp_product_categories', v_rows, 'SUCCESS',
                            format('Lookup rebuilt, %s rows merged from 2 sources.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_product_categories',
                                'bl_cl.lkp_product_categories', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
