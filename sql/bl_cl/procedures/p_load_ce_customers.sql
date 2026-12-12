-- Customers — source-specific, SCD1 (insert new + overwrite changed). Feed via bl_cl.f_src_customers().

CREATE OR REPLACE PROCEDURE bl_cl.p_load_ce_customers()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    MERGE INTO bl_3nf.ce_customers AS tgt
    USING bl_cl.f_src_customers() AS stg
    ON tgt.source_system = stg.src_system
       AND tgt.source_entity = stg.src_entity
       AND tgt.source_id = stg.customer_id
    WHEN MATCHED AND (
           tgt.cust_name          IS DISTINCT FROM COALESCE(NULLIF(stg.cust_name, ''), 'n. a.')
        OR tgt.cust_email         IS DISTINCT FROM COALESCE(NULLIF(stg.cust_email, ''), 'n. a.')
        OR tgt.cust_phone         IS DISTINCT FROM COALESCE(NULLIF(stg.cust_phone, ''), 'n. a.')
        OR tgt.cust_city          IS DISTINCT FROM COALESCE(NULLIF(stg.cust_city, ''), 'n. a.')
        OR tgt.cust_country       IS DISTINCT FROM COALESCE(NULLIF(stg.cust_country_std, ''), NULLIF(stg.cust_country, ''), 'n. a.')
        OR tgt.cust_gender        IS DISTINCT FROM COALESCE(NULLIF(stg.cust_gender, ''), 'n. a.')
        OR tgt.cust_date_of_birth IS DISTINCT FROM COALESCE(NULLIF(stg.cust_date_of_birth, '')::DATE, DATE '1900-01-01')
        OR tgt.cust_job_title     IS DISTINCT FROM COALESCE(NULLIF(stg.cust_job_title, ''), 'n. a.')
    ) THEN
        UPDATE SET
            cust_name          = COALESCE(NULLIF(stg.cust_name, ''), 'n. a.'),
            cust_email         = COALESCE(NULLIF(stg.cust_email, ''), 'n. a.'),
            cust_phone         = COALESCE(NULLIF(stg.cust_phone, ''), 'n. a.'),
            cust_city          = COALESCE(NULLIF(stg.cust_city, ''), 'n. a.'),
            cust_country       = COALESCE(NULLIF(stg.cust_country_std, ''), NULLIF(stg.cust_country, ''), 'n. a.'),
            cust_gender        = COALESCE(NULLIF(stg.cust_gender, ''), 'n. a.'),
            cust_date_of_birth = COALESCE(NULLIF(stg.cust_date_of_birth, '')::DATE, DATE '1900-01-01'),
            cust_job_title     = COALESCE(NULLIF(stg.cust_job_title, ''), 'n. a.'),
            update_dt          = current_date
    WHEN NOT MATCHED THEN
        INSERT (customer_id, customer_src_id, cust_name, cust_email, cust_phone,
                cust_city, cust_country, cust_gender, cust_date_of_birth, cust_job_title,
                source_system, source_entity, source_id, insert_dt, update_dt)
        VALUES (nextval('bl_3nf.seq_ce_customers'),
                stg.customer_id,
                COALESCE(NULLIF(stg.cust_name, ''), 'n. a.'),
                COALESCE(NULLIF(stg.cust_email, ''), 'n. a.'),
                COALESCE(NULLIF(stg.cust_phone, ''), 'n. a.'),
                COALESCE(NULLIF(stg.cust_city, ''), 'n. a.'),
                COALESCE(NULLIF(stg.cust_country_std, ''), NULLIF(stg.cust_country, ''), 'n. a.'),
                COALESCE(NULLIF(stg.cust_gender, ''), 'n. a.'),
                COALESCE(NULLIF(stg.cust_date_of_birth, '')::DATE, DATE '1900-01-01'),
                COALESCE(NULLIF(stg.cust_job_title, ''), 'n. a.'),
                stg.src_system,
                stg.src_entity,
                stg.customer_id,
                current_date,
                current_date);

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_ce_customers',
                            'bl_3nf.ce_customers', v_rows, 'SUCCESS',
                            format('SCD1 load via MERGE, %s rows inserted or updated.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_ce_customers',
                                'bl_3nf.ce_customers', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Employees — source-specific, SCD2. FOR loop over query result: each row needs
-- a compare against the active version, then close-old + insert-new.
-- Fixed per mentor feedback:
--   (1) "SCD2 changes on the same day can create invalid date ranges" --
--       fixed by capturing ONE clock_timestamp() per change and using it
--       for both the closing end_dt of the old version and the opening
--       start_dt of the new version. Ranges now always touch cleanly and
--       never go backwards, no matter how many times this runs on the
--       same calendar day.
--   (2) "SCD2 does not support historical employee attribution... uses
--       load-time dates" -- this remains a genuine data-availability
--       limitation, not a code defect: the source files contain sales
--       transactions, not an HR change log, so there is no real
--       business-effective-date for "when did this employee's position
--       change" anywhere in the data. start_dt/end_dt necessarily reflect
--       load time. If the source ever provided a true effective-date
--       field for employee attribute changes, that field -- not
--       clock_timestamp() -- would populate start_dt here instead.;
