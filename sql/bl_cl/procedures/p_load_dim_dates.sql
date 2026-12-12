-- DIM_DATES: calendar dimension, generated directly (not sourced from either
-- system - a date calendar is universal, not source-specific). All attributes
-- derived from the date itself via EXTRACT/to_char, not copied from ce_dates,
-- since ce_dates.quarter is text and can hold 'n. a.' - casting that to the
-- integer column here would fail. Idempotent: PK conflict does nothing, so a
-- rerun with the same range affects 0 rows.

CREATE OR REPLACE PROCEDURE bl_cl.p_load_dim_dates(
    p_start_date DATE DEFAULT DATE '2023-01-01',
    p_end_date   DATE DEFAULT DATE '2025-12-31'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    INSERT INTO bl_dm.dim_dates
        (date_surr_id, date_src_id, full_date, day, day_name, day_of_week,
         month, month_name, quarter, year, is_weekend,
         insert_dt, source_system, source_entity)
    SELECT d::DATE,
           to_char(d, 'YYYYMMDD'),
           d::DATE,
           EXTRACT(DAY FROM d)::INT,
           to_char(d, 'FMDay'),
           EXTRACT(ISODOW FROM d)::INT,
           EXTRACT(MONTH FROM d)::INT,
           to_char(d, 'FMMonth'),
           EXTRACT(QUARTER FROM d)::INT,
           EXTRACT(YEAR FROM d)::INT,
           CASE WHEN EXTRACT(ISODOW FROM d) IN (6, 7) THEN 'Y' ELSE 'N' END,
           current_date,
           'calendar',
           'generated'
    FROM generate_series(p_start_date, p_end_date, INTERVAL '1 day') AS d
    ON CONFLICT (date_surr_id) DO NOTHING;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_dim_dates',
                            'bl_dm.dim_dates', v_rows, 'SUCCESS',
                            format('Calendar load, %s new date rows inserted.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_dim_dates',
                                'bl_dm.dim_dates', 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Master: load all dimensions (dates first - no dependency; stores before
-- employees for FK);
