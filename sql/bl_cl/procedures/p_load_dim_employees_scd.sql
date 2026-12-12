-- DIM_EMPLOYEES_SCD (SCD2): cursor FOR loop, close old + insert new

CREATE OR REPLACE PROCEDURE bl_cl.p_load_dim_employees_scd()
LANGUAGE plpgsql
AS $$
DECLARE
    rec           RECORD;
    v_store_surr  BIGINT;
    v_changed     BOOLEAN;
    v_active_id   BIGINT;
    v_now         TIMESTAMP;
    v_inserted    INT := 0;
    v_closed      INT := 0;
BEGIN
    FOR rec IN
        SELECT e.employee_src_id, e.emp_store_id, e.emp_name, e.emp_position,
               e.emp_hire_date, e.emp_email, e.emp_employment_type, e.emp_department,
               e.source_system, e.source_entity
        FROM bl_3nf.ce_employees_scd e
        WHERE e.is_active = 'Y'
          AND e.employee_id <> -1
    LOOP
        SELECT ds.store_surr_id
        INTO   v_store_surr
        FROM   bl_3nf.ce_stores cs
        JOIN   bl_dm.dim_stores ds
               ON ds.source_system = cs.source_system
              AND ds.store_src_id  = cs.store_src_id
        WHERE  cs.store_id     = rec.emp_store_id
          AND  cs.source_system = rec.source_system
        LIMIT  1;

        v_store_surr := COALESCE(v_store_surr, -1);

        v_active_id := NULL;
        SELECT d.employee_surr_id
        INTO   v_active_id
        FROM   bl_dm.dim_employees_scd d
        WHERE  d.source_system  = rec.source_system
          AND  d.employee_src_id = rec.employee_src_id
          AND  d.is_active      = 'Y';

        IF v_active_id IS NOT NULL THEN
            SELECT (
                   d.emp_name            IS DISTINCT FROM COALESCE(NULLIF(rec.emp_name, ''), 'n.a.')
                OR d.emp_position        IS DISTINCT FROM COALESCE(NULLIF(rec.emp_position, ''), 'n.a.')
                OR d.emp_hire_date       IS DISTINCT FROM COALESCE(rec.emp_hire_date, DATE '1900-01-01')
                OR d.emp_email           IS DISTINCT FROM COALESCE(NULLIF(rec.emp_email, ''), 'n.a.')
                OR d.emp_employment_type IS DISTINCT FROM COALESCE(NULLIF(rec.emp_employment_type, ''), 'n.a.')
                OR d.emp_department      IS DISTINCT FROM COALESCE(NULLIF(rec.emp_department, ''), 'n.a.')
                OR d.store_surr_id       IS DISTINCT FROM v_store_surr
            )
            INTO v_changed
            FROM bl_dm.dim_employees_scd d
            WHERE d.employee_surr_id = v_active_id;

            IF NOT v_changed THEN
                CONTINUE;
            END IF;

            v_now := clock_timestamp();

            UPDATE bl_dm.dim_employees_scd
            SET end_dt    = v_now,
                is_active = 'N'
            WHERE employee_surr_id = v_active_id;

            v_closed := v_closed + 1;
        ELSE
            v_now := clock_timestamp();
        END IF;

        INSERT INTO bl_dm.dim_employees_scd
            (employee_surr_id, employee_src_id, store_surr_id, emp_name, emp_position,
             emp_hire_date, emp_email, emp_employment_type, emp_department,
             start_dt, end_dt, is_active, insert_dt, source_system, source_entity)
        VALUES
            (nextval('bl_dm.seq_dim_employees_scd'),
             rec.employee_src_id,
             v_store_surr,
             COALESCE(NULLIF(rec.emp_name, ''), 'n.a.'),
             COALESCE(NULLIF(rec.emp_position, ''), 'n.a.'),
             COALESCE(rec.emp_hire_date, DATE '1900-01-01'),
             COALESCE(NULLIF(rec.emp_email, ''), 'n.a.'),
             COALESCE(NULLIF(rec.emp_employment_type, ''), 'n.a.'),
             COALESCE(NULLIF(rec.emp_department, ''), 'n.a.'),
             v_now, TIMESTAMP '9999-12-31 23:59:59', 'Y',
             current_date, rec.source_system, rec.source_entity);

        v_inserted := v_inserted + 1;
    END LOOP;

    CALL bl_cl.p_log_insert('bl_cl.p_load_dim_employees_scd',
                            'bl_dm.dim_employees_scd', v_inserted, 'SUCCESS',
                            format('SCD2 load, %s versions inserted, %s closed.',
                                   v_inserted, v_closed));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_dim_employees_scd',
                                'bl_dm.dim_employees_scd', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;

-- DIM_DATES: calendar dimension, generated directly (not sourced from either
-- system - a date calendar is universal, not source-specific). All attributes
-- derived from the date itself via EXTRACT/to_char, not copied from ce_dates,
-- since ce_dates.quarter is text and can hold 'n. a.' - casting that to the
-- integer column here would fail. Idempotent: PK conflict does nothing, so a
-- rerun with the same range affects 0 rows.;
