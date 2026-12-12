-- DM FACT - one month loaded and attached as a partition.

CREATE OR REPLACE PROCEDURE bl_cl.p_load_fct_sales_month(p_month_start DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows        INT := 0;
    v_month_start DATE := date_trunc('month', p_month_start)::DATE;
    v_month_end   DATE := (date_trunc('month', p_month_start) + INTERVAL '1 month')::DATE;
    v_part        TEXT := 'fct_sales_dd_' || to_char(v_month_start, 'YYYY_MM');
    v_part_q      TEXT := 'bl_dm.' || quote_ident(v_part);
BEGIN
    -- If already attached, detach and drop (repeatable reload).
    IF EXISTS (
        SELECT 1 FROM pg_inherits i
        JOIN pg_class c ON c.oid = i.inhrelid
        WHERE c.relname = v_part
    ) THEN
        EXECUTE format('ALTER TABLE bl_dm.fct_sales_dd DETACH PARTITION %s', v_part_q);
    END IF;
    EXECUTE format('DROP TABLE IF EXISTS %s', v_part_q);

    -- Standalone table, same shape as the parent.
    EXECUTE format('CREATE TABLE %s (LIKE bl_dm.fct_sales_dd INCLUDING DEFAULTS INCLUDING CONSTRAINTS)', v_part_q);

    -- Load the month from 3NF, resolving DM surrogate keys.
    EXECUTE format($ins$
        INSERT INTO %s
            (event_dt, customer_surr_id, product_surr_id, store_surr_id,
             employee_surr_id, sale_src_id, fct_gross_sales_amt, fct_net_sales_amt,
             fct_cost_amt, fct_margin_amt, fct_discount_amt, fct_margin_pct,
             insert_dt, update_dt, source_system, source_entity)
        SELECT f.date_surr_id,
               COALESCE(dc.customer_surr_id, -1),
               COALESCE(dp.product_surr_id, -1),
               COALESCE(ds.store_surr_id, -1),
               COALESCE(de.employee_surr_id, -1),
               f.sale_src_id,
               f.gross_sales_amount, f.net_sales_amount, f.cost_amount,
               f.margin_amount, f.discount,
               CASE WHEN f.gross_sales_amount <> 0
                    THEN round((f.margin_amount / f.gross_sales_amount * 100)::numeric, 4)
                    ELSE 0 END,
               current_date, current_date, f.source_system, f.source_entity
        FROM bl_3nf.ce_sales f
        JOIN bl_3nf.ce_customers      cc ON cc.customer_id = f.customer_id
        JOIN bl_3nf.ce_products       cp ON cp.product_id  = f.product_id
        JOIN bl_3nf.ce_stores         cs ON cs.store_id    = f.store_id
        LEFT JOIN bl_3nf.ce_employees_scd ce ON ce.employee_id = f.employee_id
        LEFT JOIN bl_dm.dim_customers dc ON dc.source_system = cc.source_system AND dc.customer_src_id = cc.customer_src_id
        LEFT JOIN bl_dm.dim_products  dp ON dp.source_system = cp.source_system AND dp.product_src_id  = cp.product_src_id
        LEFT JOIN bl_dm.dim_stores    ds ON ds.source_system = cs.source_system AND ds.store_src_id    = cs.store_src_id
        LEFT JOIN LATERAL (
            SELECT d.employee_surr_id
            FROM bl_dm.dim_employees_scd d
            WHERE d.source_system   = ce.source_system
              AND d.employee_src_id = ce.employee_src_id
            ORDER BY
                -- Prefer the version whose validity window actually covers the sale date.
                CASE WHEN f.date_surr_id >= d.start_dt AND f.date_surr_id < d.end_dt THEN 1 ELSE 0 END DESC,
                -- SCD2 dates here are load-time, not business-time, so historical sales
                -- won't match any window above; fall back to the current active version.
                CASE WHEN d.is_active = 'Y' THEN 1 ELSE 0 END DESC,
                d.start_dt DESC
            LIMIT 1
        ) de ON TRUE
        WHERE f.date_surr_id >= %L AND f.date_surr_id < %L
    $ins$, v_part_q, v_month_start, v_month_end);

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    -- Attach the loaded month as a partition.
    EXECUTE format(
        'ALTER TABLE bl_dm.fct_sales_dd ATTACH PARTITION %s FOR VALUES FROM (%L) TO (%L)',
        v_part_q, v_month_start, v_month_end);

    CALL bl_cl.p_log_insert('bl_cl.p_load_fct_sales_month',
                            'bl_dm.fct_sales_dd', v_rows, 'SUCCESS',
                            format('Partition %s loaded and attached, %s rows.', v_part, v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_fct_sales_month',
                                'bl_dm.fct_sales_dd', 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- Rolling window - load last N months, prune older partitions.;
