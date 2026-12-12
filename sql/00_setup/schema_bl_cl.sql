-- ===========================================================================
-- Task 7 — PL/pgSQL. Loading 3NF objects.
-- Depends on: homework6_fixed_ddl.sql
-- Scope: BL_3NF dimensions. Fact table (ce_sales) excluded per task.
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- Prerequisites and privileges
-- ---------------------------------------------------------------------------


CREATE SCHEMA IF NOT EXISTS bl_cl;

-- BL_CL is where the loading code lives, so it needs to read the source schemas
-- and read/write BL_3NF. Granted to the current user (the schema owner running
-- this script); replace current_user with a dedicated role if your setup uses one.;
