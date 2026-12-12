CREATE OR REPLACE PROCEDURE bl_cl.p_load_lkp_dates()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    TRUNCATE bl_cl.lkp_dates;

    INSERT INTO bl_cl.lkp_dates
        (date_id, full_date, day, day_name, day_of_week, month, month_name,
         quarter, year, is_weekend, src_system, src_entity)
    SELECT DISTINCT ON (full_date)
           date_id, full_date, day, day_name, day_of_week, month, month_name,
           quarter, year, is_weekend, src_system, src_entity
    FROM (
        SELECT date_id, full_date, day, day_name, day_of_week, month, month_name,
               quarter, year, is_weekend,
               'sa_us_sales' AS src_system, 'src_us_sales' AS src_entity
        FROM sa_us_sales.src_us_sales
        WHERE full_date IS NOT NULL AND full_date <> ''
        UNION ALL
        SELECT date_id, full_date, day, day_name, day_of_week, month, month_name,
               quarter, year, is_weekend,
               'sa_intl_sales', 'src_intl_sales'
        FROM sa_intl_sales.src_intl_sales
        WHERE full_date IS NOT NULL AND full_date <> ''
    ) both_sources
    ORDER BY full_date, src_system;

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_dates',
                            'bl_cl.lkp_dates', v_rows, 'SUCCESS',
                            format('Lookup rebuilt, %s rows merged from 2 sources.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_dates',
                                'bl_cl.lkp_dates', 0, 'ERROR',
                                SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- ---------------------------------------------------------------------------
-- BL_3NF dimensions — incremental SCD1/SCD2. SCD1 tables INSERT new business
-- keys and UPDATE changed attributes (ON CONFLICT DO UPDATE, guarded by
-- IS DISTINCT FROM so unchanged rows are untouched). Second run on unchanged
-- source data affects 0 rows. Guard: natural key (conformed) or full triplet.
-- Order: categories -> subcategories -> products; stores -> employees.
-- ---------------------------------------------------------------------------

-- Product categories — conformed, SCD1.;
