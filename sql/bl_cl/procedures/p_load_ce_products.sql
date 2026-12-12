-- Products — conformed, SCD1 (insert new + overwrite changed). Unresolved FK falls back to -1.

CREATE OR REPLACE PROCEDURE bl_cl.p_load_ce_products()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    INSERT INTO bl_3nf.ce_products
        (product_id, product_src_id, subcategory_id, prod_description,
         prod_color_variant, prod_unit_cost_ratio, prod_price_tier,
         source_system, source_entity, source_id, insert_dt, update_dt)
    SELECT nextval('bl_3nf.seq_ce_products'),
           stg.product_id,
           COALESCE(sub.subcategory_id, -1),
           COALESCE(NULLIF(stg.prod_description, ''), 'n. a.'),
           COALESCE(NULLIF(stg.color_product, ''), 'n. a.'),
           COALESCE(NULLIF(stg.prod_unit_cost_ratio, '')::NUMERIC(5,4), -1),
           COALESCE(NULLIF(stg.prod_price_tier, ''), 'n. a.'),
           stg.src_system,
           stg.src_entity,
           stg.product_id,
           current_date,
           current_date
    FROM bl_cl.lkp_products stg
    -- Subcategory name alone isn't unique in ce_product_subcategories (its real
    -- key is subcategory_src_id + category_id - the same name can exist under
    -- more than one category). A plain join on the name alone can multiply a
    -- product into several rows. LATERAL + LIMIT 1 guarantees exactly one match
    -- per product; lkp_products doesn't carry category to disambiguate further.
    LEFT JOIN LATERAL (
        SELECT sc.subcategory_id
        FROM bl_3nf.ce_product_subcategories sc
        WHERE sc.subcategory_src_id = stg.prod_subcategory
        ORDER BY sc.subcategory_id
        LIMIT 1
    ) sub ON TRUE
    ON CONFLICT (product_src_id) DO UPDATE
       SET subcategory_id        = EXCLUDED.subcategory_id,
           prod_description       = EXCLUDED.prod_description,
           prod_color_variant     = EXCLUDED.prod_color_variant,
           prod_unit_cost_ratio   = EXCLUDED.prod_unit_cost_ratio,
           prod_price_tier        = EXCLUDED.prod_price_tier,
           source_system          = EXCLUDED.source_system,
           source_entity          = EXCLUDED.source_entity,
           source_id              = EXCLUDED.source_id,
           update_dt              = current_date
       WHERE ce_products.subcategory_id      IS DISTINCT FROM EXCLUDED.subcategory_id
          OR ce_products.prod_description     IS DISTINCT FROM EXCLUDED.prod_description
          OR ce_products.prod_color_variant   IS DISTINCT FROM EXCLUDED.prod_color_variant
          OR ce_products.prod_unit_cost_ratio IS DISTINCT FROM EXCLUDED.prod_unit_cost_ratio
          OR ce_products.prod_price_tier      IS DISTINCT FROM EXCLUDED.prod_price_tier;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_ce_products',
                            'bl_3nf.ce_products', v_rows, 'SUCCESS',
                            format('SCD1 load, %s rows inserted or updated.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_ce_products',
                                'bl_3nf.ce_products', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Dates — conformed, SCD0. PK is the date itself.;
