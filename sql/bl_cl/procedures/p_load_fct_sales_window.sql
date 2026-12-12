-- Rolling window - load last N months, prune older partitions.

CREATE OR REPLACE PROCEDURE bl_cl.p_load_fct_sales_window(p_end_month DATE, p_months INT DEFAULT 3)
LANGUAGE plpgsql
AS $$
DECLARE
    v_end    DATE := date_trunc('month', p_end_month)::DATE;
    v_start  DATE := (date_trunc('month', p_end_month) - ((p_months - 1) || ' months')::INTERVAL)::DATE;
    v_m      DATE;
    v_part   TEXT;
    v_pstart DATE;
    v_total  INT := 0;
BEGIN
    v_m := v_start;
    WHILE v_m <= v_end LOOP
        CALL bl_cl.p_load_fct_sales_month(v_m);
        v_m := (v_m + INTERVAL '1 month')::DATE;
    END LOOP;

    -- Count the rows actually present in the loaded window.
    SELECT COUNT(*) INTO v_total
    FROM bl_dm.fct_sales_dd
    WHERE event_dt >= v_start
      AND event_dt < (v_end + INTERVAL '1 month')::DATE;

    -- Prune partitions older than the window.
    FOR v_part IN
        SELECT c.relname
        FROM pg_inherits i
        JOIN pg_class c ON c.oid = i.inhrelid
        JOIN pg_class p ON p.oid = i.inhparent
        WHERE p.relname = 'fct_sales_dd'
    LOOP
        v_pstart := to_date(right(v_part, 7), 'YYYY_MM');
        IF v_pstart < v_start THEN
            EXECUTE format('ALTER TABLE bl_dm.fct_sales_dd DETACH PARTITION bl_dm.%I', v_part);
            EXECUTE format('DROP TABLE bl_dm.%I', v_part);
        END IF;
    END LOOP;

    CALL bl_cl.p_log_insert('bl_cl.p_load_fct_sales_window',
                            'bl_dm.fct_sales_dd', v_total, 'SUCCESS',
                            format('Rolling window %s..%s loaded, %s rows total.', v_start, v_end, v_total));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_fct_sales_window',
                                'bl_dm.fct_sales_dd', 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Master - 3NF fact (all data) then DM rolling window (2-3 months).;
