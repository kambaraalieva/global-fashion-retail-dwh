CREATE OR REPLACE FUNCTION bl_cl.f_src_employees()
RETURNS TABLE (
    employee_id         TEXT,
    emp_store_id        TEXT,
    emp_name            TEXT,
    emp_position        TEXT,
    emp_hire_date       TEXT,
    emp_email           TEXT,
    emp_employment_type TEXT,
    emp_department      TEXT,
    src_system          TEXT,
    src_entity          TEXT
)
LANGUAGE plpgsql
AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    (
        SELECT DISTINCT ON (s.employee_id)
               s.employee_id::TEXT,
               s.emp_store_id::TEXT,
               s.emp_name::TEXT,
               s.emp_position::TEXT,
               s.emp_hire_date::TEXT,
               s.emp_email::TEXT,
               s.emp_employment_type::TEXT,
               s.emp_department::TEXT,
               'sa_us_sales'::TEXT,
               'src_us_sales'::TEXT
        FROM sa_us_sales.src_us_sales s
        WHERE s.employee_id IS NOT NULL AND s.employee_id <> ''
        ORDER BY s.employee_id, s.invoice_id DESC, s.line_number DESC
    )
    UNION ALL
    (
        -- INTL source: store and name only.
        SELECT DISTINCT ON (s.employee_id)
               s.employee_id::TEXT,
               s.emp_store_id::TEXT,
               s.emp_name::TEXT,
               NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
               'sa_intl_sales'::TEXT,
               'src_intl_sales'::TEXT
        FROM sa_intl_sales.src_intl_sales s
        WHERE s.employee_id IS NOT NULL AND s.employee_id <> ''
        ORDER BY s.employee_id, s.invoice_id DESC, s.line_number DESC
    );
END;
$$;


-- ---------------------------------------------------------------------------
-- BL_CL lookups — cross-source merge of conformed dimensions.
-- TRUNCATE + INSERT: a lookup is a snapshot of current source state.
-- Contents identical every run; rows_affected stays constant.
-- ---------------------------------------------------------------------------;
