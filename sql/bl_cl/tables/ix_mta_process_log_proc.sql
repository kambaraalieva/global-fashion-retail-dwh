CREATE INDEX IF NOT EXISTS ix_mta_process_log_proc
    ON bl_cl.mta_process_log (procedure_name, log_datetime DESC);

-- clock_timestamp(), not now(): now() returns transaction start, so all rows
-- of one run would share a timestamp.

-- Centralized log insert. Runs in the caller's transaction: an ERROR row is
-- written, then rolled back with the failed load. The RAISE in each procedure
-- still surfaces the error to the client.;
