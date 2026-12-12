-- DIM_STORES (SCD1): dynamic SQL via EXECUTE

CREATE OR REPLACE PROCEDURE bl_cl.p_load_dim_stores()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows    INT := 0;
    v_src_sql TEXT;
BEGIN
    -- build source query as text
    v_src_sql := format($q$
        SELECT nextval('bl_dm.seq_dim_stores'),
               s.store_src_id,
               COALESCE(NULLIF(s.store_name, ''), 'n.a.'),
               COALESCE(NULLIF(s.store_city, ''), 'n.a.'),
               COALESCE(NULLIF(s.store_country, ''), 'n.a.'),
               COALESCE(NULLIF(s.store_zip_code, ''), 'n.a.'),
               COALESCE(s.store_latitude, -1),
               COALESCE(s.store_longitude, -1),
               COALESCE(s.store_num_employees, -1),
               %L::date, %L::date,
               s.source_system, s.source_entity
        FROM %I.ce_stores s
        WHERE s.store_id <> -1
    $q$, current_date, current_date, 'bl_3nf');

    EXECUTE format($q$
        INSERT INTO bl_dm.dim_stores
            (store_surr_id, store_src_id, store_name, store_city, store_country,
             store_zip_code, store_latitude, store_longitude, store_num_employees,
             insert_dt, update_dt, source_system, source_entity)
        %s
        ON CONFLICT (source_system, store_src_id) DO UPDATE
           SET store_name          = EXCLUDED.store_name,
               store_city          = EXCLUDED.store_city,
               store_country       = EXCLUDED.store_country,
               store_zip_code      = EXCLUDED.store_zip_code,
               store_latitude      = EXCLUDED.store_latitude,
               store_longitude     = EXCLUDED.store_longitude,
               store_num_employees = EXCLUDED.store_num_employees,
               update_dt           = current_date
           WHERE dim_stores.store_name          IS DISTINCT FROM EXCLUDED.store_name
              OR dim_stores.store_city          IS DISTINCT FROM EXCLUDED.store_city
              OR dim_stores.store_country       IS DISTINCT FROM EXCLUDED.store_country
              OR dim_stores.store_zip_code      IS DISTINCT FROM EXCLUDED.store_zip_code
              OR dim_stores.store_latitude      IS DISTINCT FROM EXCLUDED.store_latitude
              OR dim_stores.store_longitude     IS DISTINCT FROM EXCLUDED.store_longitude
              OR dim_stores.store_num_employees IS DISTINCT FROM EXCLUDED.store_num_employees
    $q$, v_src_sql);

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_dim_stores',
                            'bl_dm.dim_stores', v_rows, 'SUCCESS',
                            format('SCD1 load, %s rows inserted or updated.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_dim_stores',
                                'bl_dm.dim_stores', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;

-- DIM_EMPLOYEES_SCD (SCD2): cursor FOR loop, close old + insert new;
