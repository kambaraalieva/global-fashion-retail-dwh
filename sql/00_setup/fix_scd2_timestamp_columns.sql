-- Fix for mentor comment: "SCD2 changes on the same day can create
-- invalid date ranges." Root cause: start_dt/end_dt were DATE columns
-- populated with current_date / current_date - 1. If the same procedure
-- runs more than once on the same calendar day and the same employee
-- changes again, the second run closes the just-opened version with
-- end_dt = today - 1 while its own start_dt = today -- end_dt before
-- start_dt, an invalid range.
--
-- Fix: widen both columns to TIMESTAMP and populate them from a single
-- clock_timestamp() captured once per change, used for BOTH the closing
-- end_dt of the old version and the opening start_dt of the new version.
-- Ranges then always touch at exactly one point in time and never go
-- backwards, regardless of how many times the load runs on the same day.

ALTER TABLE bl_3nf.ce_employees_scd
    ALTER COLUMN start_dt TYPE TIMESTAMP,
    ALTER COLUMN end_dt   TYPE TIMESTAMP;

ALTER TABLE bl_dm.dim_employees_scd
    ALTER COLUMN start_dt TYPE TIMESTAMP,
    ALTER COLUMN end_dt   TYPE TIMESTAMP;
