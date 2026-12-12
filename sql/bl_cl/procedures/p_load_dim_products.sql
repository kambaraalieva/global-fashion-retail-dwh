-- DIM_PRODUCTS (SCD1): flattens product hierarchy into one wide row

CREATE OR REPLACE PROCEDURE bl_cl.p_load_dim_products()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    INSERT INTO bl_dm.dim_products
        (product_surr_id, product_src_id, prod_description, prod_color_variant,
         prod_unit_cost_ratio, prod_price_tier,
         prod_subcategory_id, prod_subcategory_name,
         prod_category_id, prod_category_name,
         insert_dt, update_dt, source_system, source_entity)
    SELECT nextval('bl_dm.seq_dim_products'),
           p.product_src_id,
           COALESCE(NULLIF(p.prod_description, ''), 'n.a.'),
           COALESCE(NULLIF(p.prod_color_variant, ''), 'n.a.'),
           COALESCE(p.prod_unit_cost_ratio, -1),
           COALESCE(NULLIF(p.prod_price_tier, ''), 'n.a.'),
           COALESCE(sub.subcategory_id, -1),
           COALESCE(NULLIF(sub.subcategory_name, ''), 'n.a.'),
           COALESCE(cat.category_id, -1),
           COALESCE(NULLIF(cat.category_name, ''), 'n.a.'),
           current_date, current_date,
           p.source_system, p.source_entity
    FROM bl_3nf.ce_products p
    LEFT JOIN bl_3nf.ce_product_subcategories sub ON sub.subcategory_id = p.subcategory_id
    LEFT JOIN bl_3nf.ce_product_categories    cat ON cat.category_id    = sub.category_id
    WHERE p.product_id <> -1
    ON CONFLICT (source_system, product_src_id) DO UPDATE
       SET prod_description      = EXCLUDED.prod_description,
           prod_color_variant    = EXCLUDED.prod_color_variant,
           prod_unit_cost_ratio  = EXCLUDED.prod_unit_cost_ratio,
           prod_price_tier       = EXCLUDED.prod_price_tier,
           prod_subcategory_id   = EXCLUDED.prod_subcategory_id,
           prod_subcategory_name = EXCLUDED.prod_subcategory_name,
           prod_category_id      = EXCLUDED.prod_category_id,
           prod_category_name    = EXCLUDED.prod_category_name,
           update_dt             = current_date
       WHERE dim_products.prod_description      IS DISTINCT FROM EXCLUDED.prod_description
          OR dim_products.prod_color_variant    IS DISTINCT FROM EXCLUDED.prod_color_variant
          OR dim_products.prod_unit_cost_ratio  IS DISTINCT FROM EXCLUDED.prod_unit_cost_ratio
          OR dim_products.prod_price_tier       IS DISTINCT FROM EXCLUDED.prod_price_tier
          OR dim_products.prod_subcategory_id   IS DISTINCT FROM EXCLUDED.prod_subcategory_id
          OR dim_products.prod_subcategory_name IS DISTINCT FROM EXCLUDED.prod_subcategory_name
          OR dim_products.prod_category_id      IS DISTINCT FROM EXCLUDED.prod_category_id
          OR dim_products.prod_category_name    IS DISTINCT FROM EXCLUDED.prod_category_name;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_dim_products',
                            'bl_dm.dim_products', v_rows, 'SUCCESS',
                            format('SCD1 load, %s rows inserted or updated.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_dim_products',
                                'bl_dm.dim_products', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;

-- DIM_STORES (SCD1): dynamic SQL via EXECUTE;
