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
--       clock_timestamp() -- would populate start_dt here instead.


CREATE OR REPLACE PROCEDURE bl_cl.p_load_ce_employees_scd()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rec       RECORD;
    v_active    bl_3nf.ce_employees_scd%ROWTYPE;
    v_store_id  INT;
    v_changed   BOOLEAN;
    v_now       TIMESTAMP;
    v_inserted  INT := 0;
    v_closed    INT := 0;
BEGIN
    FOR v_rec IN SELECT * FROM bl_cl.f_src_employees()
    LOOP
        -- Store surrogate key, resolved on the full triplet.
        SELECT st.store_id INTO v_store_id
        FROM bl_3nf.ce_stores st
        WHERE st.source_system = v_rec.src_system
          AND st.source_entity = v_rec.src_entity
          AND st.source_id     = v_rec.emp_store_id;

        v_store_id := COALESCE(v_store_id, -1);

        SELECT * INTO v_active
        FROM bl_3nf.ce_employees_scd e
        WHERE e.source_system = v_rec.src_system
          AND e.source_entity = v_rec.src_entity
          AND e.source_id     = v_rec.employee_id
          AND e.is_active     = 'Y'
          AND e.employee_id  <> -1;

        IF FOUND THEN
            v_changed := (
                   v_active.emp_name            IS DISTINCT FROM COALESCE(NULLIF(v_rec.emp_name, ''), 'n. a.')
                OR v_active.emp_position        IS DISTINCT FROM COALESCE(NULLIF(v_rec.emp_position, ''), 'n. a.')
                OR v_active.emp_hire_date       IS DISTINCT FROM COALESCE(NULLIF(v_rec.emp_hire_date, '')::DATE, DATE '1900-01-01')
                OR v_active.emp_email           IS DISTINCT FROM COALESCE(NULLIF(v_rec.emp_email, ''), 'n. a.')
                OR v_active.emp_employment_type IS DISTINCT FROM COALESCE(NULLIF(v_rec.emp_employment_type, ''), 'n. a.')
                OR v_active.emp_department      IS DISTINCT FROM COALESCE(NULLIF(v_rec.emp_department, ''), 'n. a.')
                OR v_active.emp_store_id        IS DISTINCT FROM v_store_id
            );

            -- Unchanged: skip. This is what makes a same-day rerun with no
            -- real changes report 0 -- restartability is unaffected by
            -- the timestamp change below.
            IF NOT v_changed THEN
                CONTINUE;
            END IF;

            -- Capture ONE instant for this change; close and open share it.
            v_now := clock_timestamp();

            UPDATE bl_3nf.ce_employees_scd
            SET end_dt    = v_now,
                is_active = 'N'
            WHERE employee_id = v_active.employee_id;

            v_closed := v_closed + 1;
        ELSE
            v_now := clock_timestamp();
        END IF;

        INSERT INTO bl_3nf.ce_employees_scd
            (employee_id, employee_src_id, emp_store_id, emp_name, emp_position,
             emp_hire_date, emp_email, emp_employment_type, emp_department,
             source_system, source_entity, source_id,
             start_dt, end_dt, is_active, insert_dt)
        VALUES (
            nextval('bl_3nf.seq_ce_employees_scd'),
            v_rec.employee_id,
            v_store_id,
            COALESCE(NULLIF(v_rec.emp_name, ''), 'n. a.'),
            COALESCE(NULLIF(v_rec.emp_position, ''), 'n. a.'),
            COALESCE(NULLIF(v_rec.emp_hire_date, '')::DATE, DATE '1900-01-01'),
            COALESCE(NULLIF(v_rec.emp_email, ''), 'n. a.'),
            COALESCE(NULLIF(v_rec.emp_employment_type, ''), 'n. a.'),
            COALESCE(NULLIF(v_rec.emp_department, ''), 'n. a.'),
            v_rec.src_system,
            v_rec.src_entity,
            v_rec.employee_id,
            v_now,
            TIMESTAMP '9999-12-31 23:59:59',
            'Y',
            current_date
        );

        v_inserted := v_inserted + 1;
    END LOOP;

    CALL bl_cl.p_log_insert('bl_cl.p_load_ce_employees_scd',
                            'bl_3nf.ce_employees_scd', v_inserted, 'SUCCESS',
                            format('SCD2 load, %s versions inserted, %s closed.',
                                   v_inserted, v_closed));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_ce_employees_scd',
                                'bl_3nf.ce_employees_scd', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- ---------------------------------------------------------------------------
-- Master procedure — full BL_3NF load in FK-safe order.
-- ---------------------------------------------------------------------------;
