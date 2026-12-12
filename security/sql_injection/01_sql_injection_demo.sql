-- =====================================================================
-- 01_sql_injection_demo.sql
-- Global Fashion Retail DWH - SQL Injection: attack and defence
--
-- Each block can be executed separately.
-- Runs against the real DWH tables (bl_dm.dim_customers, bl_dm.dim_employees_scd)
-- after sql/deploy.sql and CALL bl_cl.p_load_all(). Run the CLEAN-UP block at the end.
--
-- Scenario: a "customers by country" report built with dynamic SQL that
-- concatenates user input into the query string.
-- =====================================================================


-- =====================================================================
-- PART 1. THE VULNERABLE FUNCTION
-- User input is concatenated straight into the SQL text.
-- =====================================================================
CREATE OR REPLACE FUNCTION bl_cl.f_rpt_customers_by_country_unsafe(p_country TEXT)
RETURNS TABLE (cust_name TEXT, cust_city TEXT, cust_country TEXT)
LANGUAGE plpgsql
AS $$
DECLARE
    v_sql TEXT;
BEGIN
    v_sql := 'SELECT cust_name::text, cust_city::text, cust_country::text
                FROM bl_dm.dim_customers
               WHERE cust_country = ''' || p_country || '''';

    RAISE NOTICE 'Executed SQL: %', v_sql;   -- prints the final SQL text
    RETURN QUERY EXECUTE v_sql;
END;
$$;


-- 1.1 Normal use - works as intended
SELECT * FROM bl_cl.f_rpt_customers_by_country_unsafe('Germany');


-- 1.2 ATTACK: tautology  ->  WHERE cust_country = '' OR '1'='1'
--     The condition is always TRUE: every customer in every country is returned.
SELECT * FROM bl_cl.f_rpt_customers_by_country_unsafe(''' OR ''1''=''1');


-- 1.3 ATTACK: UNION-based data theft
--     The report is only meant to show name/city/country, but the attacker
--     appends a second query and reads customer e-mails and phone numbers (PII).
SELECT * FROM bl_cl.f_rpt_customers_by_country_unsafe(
    'x'' UNION ALL SELECT cust_name, cust_email, cust_phone FROM bl_dm.dim_customers --');


-- 1.4 ATTACK: reading a table the report never touches (employee data)
SELECT * FROM bl_cl.f_rpt_customers_by_country_unsafe(
    'x'' UNION ALL SELECT emp_name, emp_email, emp_position FROM bl_dm.dim_employees_scd --');


-- 1.5 ATTACK: reconnaissance - who am I, which server, which tables exist
SELECT * FROM bl_cl.f_rpt_customers_by_country_unsafe(
    'x'' UNION ALL SELECT current_user::text, version(), current_database()::text --');

SELECT * FROM bl_cl.f_rpt_customers_by_country_unsafe(
    'x'' UNION ALL SELECT table_schema::text, table_name::text, ''table''
       FROM information_schema.tables
      WHERE table_schema IN (''bl_dm'',''bl_3nf'',''bl_cl'',''sa'') --');


-- =====================================================================
-- PART 2. THE SAME BUG IN IDENTIFIERS (partition maintenance)
-- Partition maintenance builds table names dynamically. If a name were
-- taken from input and concatenated, a second command could be chained.
-- The production procedures (p_load_fct_sales_month, p_load_fct_sales_window)
-- avoid this with quote_ident() / format('%I'). The unsafe version below
-- runs only against a scratch table, bl_cl.demo_victim.
-- =====================================================================
CREATE TABLE IF NOT EXISTS bl_cl.demo_victim (id INT);
INSERT INTO bl_cl.demo_victim VALUES (1),(2),(3);

CREATE OR REPLACE PROCEDURE bl_cl.p_drop_old_partition_unsafe(p_partition_name TEXT)
LANGUAGE plpgsql
AS $$
DECLARE
    v_sql TEXT := 'DROP TABLE IF EXISTS bl_dm.' || p_partition_name;
BEGIN
    RAISE NOTICE 'Executed SQL: %', v_sql;
    EXECUTE v_sql;
END;
$$;

SELECT count(*) AS rows_before FROM bl_cl.demo_victim;          -- 3

-- ATTACK: a "partition name" that carries a second statement
CALL bl_cl.p_drop_old_partition_unsafe('fct_sales_dd_1990_01; DELETE FROM bl_cl.demo_victim');

SELECT count(*) AS rows_after FROM bl_cl.demo_victim;           -- 0  -> data destroyed


-- =====================================================================
-- PART 3. THE FIXES
-- =====================================================================

-- 3.1 Best fix: no dynamic SQL at all. A plain query in PL/pgSQL is
--     automatically parameterised - input can only ever be a VALUE.
CREATE OR REPLACE FUNCTION bl_cl.f_rpt_customers_by_country(p_country TEXT)
RETURNS TABLE (cust_name TEXT, cust_city TEXT, cust_country TEXT)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    RETURN QUERY
    SELECT c.cust_name::text, c.cust_city::text, c.cust_country::text
      FROM bl_dm.dim_customers c
     WHERE c.cust_country = p_country;
END;
$$;

-- 3.2 If dynamic SQL is really needed: bind values with USING ($1),
--     never by concatenation.
CREATE OR REPLACE FUNCTION bl_cl.f_rpt_customers_by_country_dyn(p_country TEXT)
RETURNS TABLE (cust_name TEXT, cust_city TEXT, cust_country TEXT)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    RETURN QUERY EXECUTE
        'SELECT cust_name::text, cust_city::text, cust_country::text
           FROM bl_dm.dim_customers
          WHERE cust_country = $1'
    USING p_country;
END;
$$;

-- Same attacks, now harmless: the whole string is treated as a country name
SELECT * FROM bl_cl.f_rpt_customers_by_country('Germany');                  -- 1 row
SELECT * FROM bl_cl.f_rpt_customers_by_country(''' OR ''1''=''1');          -- 0 rows
SELECT * FROM bl_cl.f_rpt_customers_by_country_dyn(
    'x'' UNION ALL SELECT emp_name, emp_email, emp_position FROM bl_dm.dim_employees_scd --'); -- 0 rows


-- 3.3 Identifiers (table / partition names) can't be bound with USING.
--     Use format('%I') which quotes them safely, and validate the input.
CREATE OR REPLACE PROCEDURE bl_cl.p_drop_old_partition(p_partition_name TEXT)
LANGUAGE plpgsql
AS $$
BEGIN
    -- whitelist: only names that look like our monthly partitions
    IF p_partition_name !~ '^fct_sales_dd_[0-9]{4}_[0-9]{2}$' THEN
        RAISE EXCEPTION 'Invalid partition name: %', p_partition_name;
    END IF;

    EXECUTE format('DROP TABLE IF EXISTS bl_dm.%I', p_partition_name);
END;
$$;

INSERT INTO bl_cl.demo_victim VALUES (1),(2),(3);
-- Attack is rejected before anything runs:
CALL bl_cl.p_drop_old_partition('fct_sales_dd_1990_01; DELETE FROM bl_cl.demo_victim');
-- ERROR: Invalid partition name ...
SELECT count(*) AS rows_still_there FROM bl_cl.demo_victim;     -- 3


-- =====================================================================
-- PART 4. DEFENCE IN DEPTH - LEAST PRIVILEGE
-- Even if a bug slips through, the reporting account should not be able
-- to read PII or change data. The report runs as a read-only role that
-- can only EXECUTE the safe function.
-- =====================================================================
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'bi_report_user') THEN
        CREATE ROLE bi_report_user LOGIN PASSWORD 'change_me';
    END IF;
END $$;

REVOKE ALL ON ALL TABLES IN SCHEMA bl_dm, bl_cl FROM bi_report_user;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA bl_cl FROM PUBLIC;
GRANT USAGE ON SCHEMA bl_cl TO bi_report_user;

-- The safe function runs with its owner's rights, the caller only gets EXECUTE.
ALTER FUNCTION bl_cl.f_rpt_customers_by_country(TEXT) SECURITY DEFINER SET search_path = bl_dm, pg_temp;
GRANT EXECUTE ON FUNCTION bl_cl.f_rpt_customers_by_country(TEXT) TO bi_report_user;

-- Demo as the restricted user
SET ROLE bi_report_user;
SELECT * FROM bl_cl.f_rpt_customers_by_country('China');        -- works
SELECT * FROM bl_dm.dim_customers;                              -- ERROR: permission denied
SELECT * FROM bl_cl.f_rpt_customers_by_country_unsafe('China'); -- ERROR: permission denied
RESET ROLE;


-- =====================================================================
-- CLEAN-UP (run after the demo; removes the vulnerable objects)
-- =====================================================================
-- DROP FUNCTION  IF EXISTS bl_cl.f_rpt_customers_by_country_unsafe(TEXT);
-- DROP PROCEDURE IF EXISTS bl_cl.p_drop_old_partition_unsafe(TEXT);
-- DROP TABLE     IF EXISTS bl_cl.demo_victim;
