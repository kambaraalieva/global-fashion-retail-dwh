-- ---------------------------------------------------------------------------
-- Functions returning table — cleansed cross-source feed, all text
-- ---------------------------------------------------------------------------


CREATE OR REPLACE FUNCTION bl_cl.f_src_customers()
RETURNS TABLE (
    customer_id        TEXT,
    cust_name          TEXT,
    cust_email         TEXT,
    cust_phone         TEXT,
    cust_city          TEXT,
    cust_country       TEXT,
    cust_country_std   TEXT,
    cust_gender        TEXT,
    cust_date_of_birth TEXT,
    cust_job_title     TEXT,
    src_system         TEXT,
    src_entity         TEXT
)
LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    (
        SELECT DISTINCT ON (s.customer_id)
               s.customer_id::TEXT,
               s.cust_name::TEXT,
               s.cust_email::TEXT,
               s.cust_phone::TEXT,
               s.cust_city::TEXT,
               s.cust_country::TEXT,
               s.cust_country_std::TEXT,
               s.cust_gender::TEXT,
               s.cust_date_of_birth::TEXT,
               s.cust_job_title::TEXT,
               'sa_us_sales'::TEXT,
               'src_us_sales'::TEXT
        FROM sa_us_sales.src_us_sales s
        WHERE s.customer_id IS NOT NULL AND s.customer_id <> ''
        ORDER BY s.customer_id, s.invoice_id DESC, s.line_number DESC
    )
    UNION ALL
    (
        -- INTL source: name / city / country only. Rest -> NULL -> 'n. a.' on load.
        SELECT DISTINCT ON (s.customer_id)
               s.customer_id::TEXT,
               s.cust_name::TEXT,
               NULL::TEXT,
               NULL::TEXT,
               s.cust_city::TEXT,
               s.cust_country::TEXT,
               s.cust_country_std::TEXT,
               NULL::TEXT,
               NULL::TEXT,
               NULL::TEXT,
               'sa_intl_sales'::TEXT,
               'src_intl_sales'::TEXT
        FROM sa_intl_sales.src_intl_sales s
        WHERE s.customer_id IS NOT NULL AND s.customer_id <> ''
        ORDER BY s.customer_id, s.invoice_id DESC, s.line_number DESC
    );
END;
$$;
