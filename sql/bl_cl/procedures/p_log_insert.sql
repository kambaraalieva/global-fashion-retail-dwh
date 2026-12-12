-- clock_timestamp(), not now(): now() returns transaction start, so all rows
-- of one run would share a timestamp.

-- Centralized log insert. Runs in the caller's transaction: an ERROR row is
-- written, then rolled back with the failed load. The RAISE in each procedure
-- still surfaces the error to the client.

CREATE OR REPLACE PROCEDURE bl_cl.p_log_insert(
    p_procedure_name VARCHAR,
    p_target_table   VARCHAR,
    p_rows_affected  INT,
    p_status         VARCHAR,
    p_message        TEXT,
    p_error_code     VARCHAR DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO bl_cl.mta_process_log
        (procedure_name, target_table, rows_affected, log_status, log_message, error_code)
    VALUES (p_procedure_name, p_target_table, COALESCE(p_rows_affected, 0),
            p_status, p_message, p_error_code);

EXCEPTION
    WHEN OTHERS THEN
        -- Logging never breaks a load.
        RAISE WARNING 'Logging failed for %: %', p_procedure_name, SQLERRM;
END;
$$;


-- ---------------------------------------------------------------------------
-- Functions returning table — cleansed cross-source feed, all text
-- ---------------------------------------------------------------------------;
