-- DIM_CUSTOMERS (SCD1): cursor + composite type + upsert

CREATE OR REPLACE PROCEDURE bl_cl.p_load_dim_customers()
LANGUAGE plpgsql
AS $$
DECLARE
    v_cur   refcursor;
    v_rec   bl_cl.t_dim_customer_rec;
    v_rows  INT := 0;
BEGIN
    -- open cursor over source
    OPEN v_cur FOR
        SELECT c.customer_src_id,
               c.cust_name,
               c.cust_city,
               c.cust_country,
               c.cust_email,
               c.cust_phone,
               c.cust_gender,
               c.cust_date_of_birth,
               c.cust_job_title,
               c.source_system,
               c.source_entity
        FROM bl_3nf.ce_customers c
        WHERE c.customer_id <> -1;

    LOOP
        FETCH v_cur INTO v_rec;
        EXIT WHEN NOT FOUND;

        INSERT INTO bl_dm.dim_customers
            (customer_surr_id, customer_src_id, cust_name, cust_city, cust_country,
             cust_email, cust_phone, cust_gender, cust_date_of_birth, cust_job_title,
             insert_dt, update_dt, source_system, source_entity)
        VALUES
            (nextval('bl_dm.seq_dim_customers'),
             v_rec.customer_src_id,
             COALESCE(NULLIF(v_rec.cust_name, ''), 'n.a.'),
             COALESCE(NULLIF(v_rec.cust_city, ''), 'n.a.'),
             COALESCE(NULLIF(v_rec.cust_country, ''), 'n.a.'),
             COALESCE(NULLIF(v_rec.cust_email, ''), 'n.a.'),
             COALESCE(NULLIF(v_rec.cust_phone, ''), 'n.a.'),
             COALESCE(NULLIF(v_rec.cust_gender, ''), 'n.a.'),
             COALESCE(v_rec.cust_date_of_birth, DATE '1900-01-01'),
             COALESCE(NULLIF(v_rec.cust_job_title, ''), 'n.a.'),
             current_date, current_date,
             v_rec.source_system, v_rec.source_entity)
        ON CONFLICT (source_system, customer_src_id) DO UPDATE
           SET cust_name          = EXCLUDED.cust_name,
               cust_city          = EXCLUDED.cust_city,
               cust_country       = EXCLUDED.cust_country,
               cust_email         = EXCLUDED.cust_email,
               cust_phone         = EXCLUDED.cust_phone,
               cust_gender        = EXCLUDED.cust_gender,
               cust_date_of_birth = EXCLUDED.cust_date_of_birth,
               cust_job_title     = EXCLUDED.cust_job_title,
               update_dt          = current_date
           WHERE dim_customers.cust_name          IS DISTINCT FROM EXCLUDED.cust_name
              OR dim_customers.cust_city          IS DISTINCT FROM EXCLUDED.cust_city
              OR dim_customers.cust_country       IS DISTINCT FROM EXCLUDED.cust_country
              OR dim_customers.cust_email         IS DISTINCT FROM EXCLUDED.cust_email
              OR dim_customers.cust_phone         IS DISTINCT FROM EXCLUDED.cust_phone
              OR dim_customers.cust_gender        IS DISTINCT FROM EXCLUDED.cust_gender
              OR dim_customers.cust_date_of_birth IS DISTINCT FROM EXCLUDED.cust_date_of_birth
              OR dim_customers.cust_job_title     IS DISTINCT FROM EXCLUDED.cust_job_title;

        IF FOUND THEN
            v_rows := v_rows + 1;
        END IF;
    END LOOP;

    CLOSE v_cur;

    CALL bl_cl.p_log_insert('bl_cl.p_load_dim_customers',
                            'bl_dm.dim_customers', v_rows, 'SUCCESS',
                            format('SCD1 load, %s rows inserted or updated.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_dim_customers',
                                'bl_dm.dim_customers', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;

-- DIM_PRODUCTS (SCD1): flattens product hierarchy into one wide row;
