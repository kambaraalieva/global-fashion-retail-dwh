-- Dates — conformed, SCD0. PK is the date itself.

CREATE OR REPLACE PROCEDURE bl_cl.p_load_ce_dates()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    INSERT INTO bl_3nf.ce_dates
        (date_surr_id, date_src_id, day_num, day_name, day_of_week, month_num,
         month_name, quarter, year_num, is_weekend,
         source_system, source_entity, source_id, insert_dt)
    SELECT stg.full_date::DATE,
           COALESCE(NULLIF(stg.date_id, ''), 'n. a.'),
           COALESCE(NULLIF(stg.day, '')::SMALLINT, -1),
           COALESCE(NULLIF(stg.day_name, ''), 'n. a.'),
           COALESCE(NULLIF(stg.day_of_week, '')::SMALLINT, -1),
           COALESCE(NULLIF(stg.month, '')::SMALLINT, -1),
           COALESCE(NULLIF(stg.month_name, ''), 'n. a.'),
           COALESCE(NULLIF(stg.quarter, ''), 'n. a.'),
           COALESCE(NULLIF(stg.year, '')::SMALLINT, -1),
           COALESCE(NULLIF(stg.is_weekend, '')::BOOLEAN, FALSE),
           stg.src_system,
           stg.src_entity,
           stg.date_id,
           current_date
    FROM bl_cl.lkp_dates stg
    WHERE NOT EXISTS (
        SELECT 1 FROM bl_3nf.ce_dates d
        WHERE d.date_surr_id = stg.full_date::DATE
    )
    ON CONFLICT (date_surr_id) DO NOTHING;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_ce_dates',
                            'bl_3nf.ce_dates', v_rows, 'SUCCESS',
                            format('Incremental load, %s new rows inserted.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_ce_dates',
                                'bl_3nf.ce_dates', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Stores — source-specific, SCD1. INTL store_country derived from the most
-- frequent customer country per store (source has no store country column).;
