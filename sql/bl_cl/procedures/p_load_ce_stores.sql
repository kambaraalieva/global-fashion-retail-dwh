-- Stores — source-specific, SCD1. INTL store_country derived from the most
-- frequent customer country per store (source has no store country column).

CREATE OR REPLACE PROCEDURE bl_cl.p_load_ce_stores()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    WITH intl_store_country AS (
        SELECT store_id,
               cust_country_std,
               ROW_NUMBER() OVER (PARTITION BY store_id ORDER BY COUNT(*) DESC) AS rn
        FROM sa_intl_sales.src_intl_sales
        WHERE store_id IS NOT NULL AND store_id <> ''
        GROUP BY store_id, cust_country_std
    ),
    stg AS (
        (
        SELECT DISTINCT ON (store_id)
               store_id, store_name, store_city, 'United States' AS store_country,
               store_zip_code, store_latitude, store_longitude, store_num_employees,
               'sa_us_sales' AS src_system, 'src_us_sales' AS src_entity
        FROM sa_us_sales.src_us_sales
        WHERE store_id IS NOT NULL AND store_id <> ''
        ORDER BY store_id, invoice_id DESC, line_number DESC
        )
        UNION ALL
        (
        SELECT DISTINCT ON (s.store_id)
               s.store_id, s.store_name, s.store_city,
               COALESCE(NULLIF(isc.cust_country_std, ''), 'n. a.') AS store_country,
               s.store_zip_code, s.store_latitude, s.store_longitude, s.store_num_employees,
               'sa_intl_sales', 'src_intl_sales'
        FROM sa_intl_sales.src_intl_sales s
        LEFT JOIN intl_store_country isc
            ON isc.store_id = s.store_id AND isc.rn = 1
        WHERE s.store_id IS NOT NULL AND s.store_id <> ''
        ORDER BY s.store_id, s.invoice_id DESC, s.line_number DESC
        )
    )
    INSERT INTO bl_3nf.ce_stores
        (store_id, store_src_id, store_name, store_city, store_country,
         store_zip_code, store_latitude, store_longitude, store_num_employees,
         source_system, source_entity, source_id, insert_dt, update_dt)
    SELECT nextval('bl_3nf.seq_ce_stores'),
           stg.store_id,
           COALESCE(NULLIF(stg.store_name, ''), 'n. a.'),
           COALESCE(NULLIF(stg.store_city, ''), 'n. a.'),
           COALESCE(NULLIF(stg.store_country, ''), 'n. a.'),
           COALESCE(NULLIF(stg.store_zip_code, ''), 'n. a.'),
           COALESCE(NULLIF(stg.store_latitude, '')::NUMERIC(9,6), -1),
           COALESCE(NULLIF(stg.store_longitude, '')::NUMERIC(9,6), -1),
           COALESCE(NULLIF(stg.store_num_employees, '')::INT, -1),
           stg.src_system,
           stg.src_entity,
           stg.store_id,
           current_date,
           current_date
    FROM stg
    ON CONFLICT (source_system, source_entity, source_id) DO UPDATE
       SET store_name          = EXCLUDED.store_name,
           store_city          = EXCLUDED.store_city,
           store_country       = EXCLUDED.store_country,
           store_zip_code      = EXCLUDED.store_zip_code,
           store_latitude      = EXCLUDED.store_latitude,
           store_longitude     = EXCLUDED.store_longitude,
           store_num_employees = EXCLUDED.store_num_employees,
           update_dt           = current_date
       WHERE ce_stores.store_name          IS DISTINCT FROM EXCLUDED.store_name
          OR ce_stores.store_city          IS DISTINCT FROM EXCLUDED.store_city
          OR ce_stores.store_country       IS DISTINCT FROM EXCLUDED.store_country
          OR ce_stores.store_zip_code      IS DISTINCT FROM EXCLUDED.store_zip_code
          OR ce_stores.store_latitude      IS DISTINCT FROM EXCLUDED.store_latitude
          OR ce_stores.store_longitude     IS DISTINCT FROM EXCLUDED.store_longitude
          OR ce_stores.store_num_employees IS DISTINCT FROM EXCLUDED.store_num_employees;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_ce_stores',
                            'bl_3nf.ce_stores', v_rows, 'SUCCESS',
                            format('SCD1 load, %s rows inserted or updated.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_ce_stores',
                                'bl_3nf.ce_stores', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Customers — source-specific, SCD1 (insert new + overwrite changed). Feed via bl_cl.f_src_customers().;
