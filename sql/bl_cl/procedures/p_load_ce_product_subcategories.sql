-- Product subcategories — conformed, SCD1. Parent resolved from category_src_id.

CREATE OR REPLACE PROCEDURE bl_cl.p_load_ce_product_subcategories()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    INSERT INTO bl_3nf.ce_product_subcategories
        (subcategory_id, subcategory_src_id, subcategory_name, category_id,
         source_system, source_entity, source_id, insert_dt, update_dt)
    SELECT nextval('bl_3nf.seq_ce_product_subcategories'),
           stg.prod_subcategory,
           stg.prod_subcategory,
           COALESCE(cat.category_id, -1),
           stg.src_system,
           stg.src_entity,
           stg.prod_subcategory,
           current_date,
           current_date
    FROM bl_cl.lkp_product_subcategories stg
    LEFT JOIN bl_3nf.ce_product_categories cat
        ON cat.category_src_id = stg.prod_category
    ON CONFLICT (subcategory_src_id, category_id) DO UPDATE
       SET subcategory_name = EXCLUDED.subcategory_name,
           source_system    = EXCLUDED.source_system,
           source_entity    = EXCLUDED.source_entity,
           source_id        = EXCLUDED.source_id,
           update_dt        = current_date
       WHERE ce_product_subcategories.subcategory_name IS DISTINCT FROM EXCLUDED.subcategory_name;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_ce_product_subcategories',
                            'bl_3nf.ce_product_subcategories', v_rows, 'SUCCESS',
                            format('SCD1 load, %s rows inserted or updated.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_ce_product_subcategories',
                                'bl_3nf.ce_product_subcategories', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Products — conformed, SCD1 (insert new + overwrite changed). Unresolved FK falls back to -1.;
