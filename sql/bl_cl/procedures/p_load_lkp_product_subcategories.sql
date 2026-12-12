CREATE OR REPLACE PROCEDURE bl_cl.p_load_lkp_product_subcategories()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    TRUNCATE bl_cl.lkp_product_subcategories;

    INSERT INTO bl_cl.lkp_product_subcategories (prod_subcategory, prod_category, src_system, src_entity)
    SELECT DISTINCT ON (prod_subcategory, prod_category)
           prod_subcategory, prod_category, src_system, src_entity
    FROM (
        SELECT prod_subcategory, prod_category,
               'sa_us_sales' AS src_system, 'src_us_sales' AS src_entity
        FROM sa_us_sales.src_us_sales
        WHERE prod_subcategory IS NOT NULL AND prod_subcategory <> ''
        UNION ALL
        SELECT prod_subcategory, prod_category, 'sa_intl_sales', 'src_intl_sales'
        FROM sa_intl_sales.src_intl_sales
        WHERE prod_subcategory IS NOT NULL AND prod_subcategory <> ''
    ) both_sources
    ORDER BY prod_subcategory, prod_category, src_system;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_product_subcategories',
                            'bl_cl.lkp_product_subcategories', v_rows, 'SUCCESS',
                            format('Lookup rebuilt, %s rows merged from 2 sources.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_product_subcategories',
                                'bl_cl.lkp_product_subcategories', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
