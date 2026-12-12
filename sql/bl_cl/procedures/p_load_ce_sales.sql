-- 3NF FACT - ce_sales, incremental, line grain.

CREATE OR REPLACE PROCEDURE bl_cl.p_load_ce_sales()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT := 0;
BEGIN
    INSERT INTO bl_3nf.ce_sales
        (sale_id, sale_src_id, customer_id, product_id, store_id, employee_id,
         date_surr_id, gross_sales_amount, net_sales_amount, cost_amount,
         margin_amount, discount, source_system, source_entity, source_id, insert_dt)
    SELECT nextval('bl_3nf.seq_ce_sales'),
           s.sale_src_id,
           COALESCE(cust.customer_id, -1),
           COALESCE(prod.product_id, -1),
           COALESCE(st.store_id, -1),
           COALESCE(emp.employee_id, -1),
           s.full_date::DATE,
           COALESCE(NULLIF(s.gross_sales_amount, '')::NUMERIC(12,2), 0),
           COALESCE(NULLIF(s.net_sales_amount, '')::NUMERIC(12,2), 0),
           COALESCE(NULLIF(s.cost_amount, '')::NUMERIC(12,2), 0),
           COALESCE(NULLIF(s.margin_amount, '')::NUMERIC(12,2), 0),
           COALESCE(NULLIF(s.transaction_discount, '')::NUMERIC(6,4), 0),
           s.src_system,
           s.src_entity,
           s.sale_src_id,
           current_date
    FROM (
        (
        SELECT DISTINCT ON (invoice_id, line_number, product_id, transaction_date)
               (invoice_id || '-' || line_number || '-' || product_id || '-'
                 || to_char(transaction_date::timestamp, 'YYYYMMDD')) AS sale_src_id,
               customer_id, product_id, store_id, employee_id, full_date,
               gross_sales_amount, net_sales_amount, cost_amount, margin_amount,
               transaction_discount,
               'sa_us_sales'  AS src_system, 'src_us_sales'  AS src_entity
        FROM sa_us_sales.src_us_sales
        WHERE invoice_id IS NOT NULL AND line_number IS NOT NULL
        ORDER BY invoice_id, line_number, product_id, transaction_date
        )
        UNION ALL
        (
        SELECT DISTINCT ON (invoice_id, line_number, product_id, transaction_date)
               (invoice_id || '-' || line_number || '-' || product_id || '-'
                 || to_char(transaction_date::timestamp, 'YYYYMMDD')),
               customer_id, product_id, store_id, employee_id, full_date,
               gross_sales_amount, net_sales_amount, cost_amount, margin_amount,
               transaction_discount,
               'sa_intl_sales', 'src_intl_sales'
        FROM sa_intl_sales.src_intl_sales
        WHERE invoice_id IS NOT NULL AND line_number IS NOT NULL
        ORDER BY invoice_id, line_number, product_id, transaction_date
        )
    ) s
    LEFT JOIN bl_3nf.ce_customers     cust ON cust.source_system = s.src_system AND cust.customer_src_id = s.customer_id
    -- Products are a shared, conformed catalog across both source systems
    -- (same global product line, not source-specific entities) - matching
    -- source_system here would incorrectly reject legitimate shared
    -- products whose single ce_products row won dedup under the OTHER
    -- system's tag. Unlike customers/stores/employees, product_src_id
    -- alone is the correct join key.
    LEFT JOIN bl_3nf.ce_products      prod ON prod.product_src_id = s.product_id
    LEFT JOIN bl_3nf.ce_stores        st   ON st.source_system  = s.src_system AND st.store_src_id     = s.store_id
    LEFT JOIN bl_3nf.ce_employees_scd emp  ON emp.source_system = s.src_system AND emp.employee_src_id = s.employee_id AND emp.is_active = 'Y'
    WHERE NOT EXISTS (
        SELECT 1 FROM bl_3nf.ce_sales f
        WHERE f.source_system = s.src_system
          AND f.source_entity = s.src_entity
          AND f.source_id     = s.sale_src_id
    );

    GET DIAGNOSTICS v_rows = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_ce_sales',
                            'bl_3nf.ce_sales', v_rows, 'SUCCESS',
                            format('Incremental fact load, %s new rows inserted.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_ce_sales',
                                'bl_3nf.ce_sales', 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;


-- DM FACT - one month loaded and attached as a partition.;
