-- ---------------------------------------------------------------------------
-- BL_3NF dimensions — incremental SCD1/SCD2. SCD1 tables INSERT new business
-- keys and UPDATE changed attributes (ON CONFLICT DO UPDATE, guarded by
-- IS DISTINCT FROM so unchanged rows are untouched). Second run on unchanged
-- source data affects 0 rows. Guard: natural key (conformed) or full triplet.
-- Order: categories -> subcategories -> products; stores -> employees.
-- ---------------------------------------------------------------------------

-- Product categories — conformed, SCD1.

CREATE OR REPLACE PROCEDURE bl_cl.p_load_ce_product_categories()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    INSERT INTO bl_3nf.ce_product_categories
        (category_id, category_src_id, category_name,
         source_system, source_entity, source_id, insert_dt, update_dt)
    SELECT nextval('bl_3nf.seq_ce_product_categories'),
           stg.prod_category,
           stg.prod_category,
           stg.src_system,
           stg.src_entity,
           stg.prod_category,
           current_date,
           current_date
    FROM bl_cl.lkp_product_categories stg
    WHERE NOT EXISTS (
        SELECT 1 FROM bl_3nf.ce_product_categories c
        WHERE c.category_src_id = stg.prod_category
    )
    ON CONFLICT (category_src_id) DO NOTHING;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_ce_product_categories',
                            'bl_3nf.ce_product_categories', v_rows, 'SUCCESS',
                            format('Incremental load, %s new rows inserted.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_ce_product_categories',
                                'bl_3nf.ce_product_categories', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Product subcategories — conformed, SCD1. Parent resolved from category_src_id.;
