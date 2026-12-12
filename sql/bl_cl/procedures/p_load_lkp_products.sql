CREATE OR REPLACE PROCEDURE bl_cl.p_load_lkp_products()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    TRUNCATE bl_cl.lkp_products;

    INSERT INTO bl_cl.lkp_products
        (product_id, prod_subcategory, prod_description, color_product,
         prod_unit_cost_ratio, prod_price_tier, src_system, src_entity)
    SELECT DISTINCT ON (product_id)
           product_id, prod_subcategory, prod_description, color_product,
           prod_unit_cost_ratio, prod_price_tier, src_system, src_entity
    FROM (
        SELECT product_id, prod_subcategory, prod_description, color_product,
               prod_unit_cost_ratio, prod_price_tier,
               'sa_us_sales' AS src_system, 'src_us_sales' AS src_entity
        FROM sa_us_sales.src_us_sales
        WHERE product_id IS NOT NULL AND product_id <> ''
        UNION ALL
        SELECT product_id, prod_subcategory, prod_description, color_product,
               prod_unit_cost_ratio, prod_price_tier,
               'sa_intl_sales', 'src_intl_sales'
        FROM sa_intl_sales.src_intl_sales
        WHERE product_id IS NOT NULL AND product_id <> ''
    ) both_sources
    ORDER BY product_id, src_system;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_products',
                            'bl_cl.lkp_products', v_rows, 'SUCCESS',
                            format('Lookup rebuilt, %s rows merged from 2 sources.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_products',
                                'bl_cl.lkp_products', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
