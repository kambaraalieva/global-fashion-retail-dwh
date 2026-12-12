-- P_LOAD_STAGING — rebuilds SRC from EXT for both sources, using the
-- lkp_countries lookup table for country name reconciliation (replacing
-- the previous hardcoded CASE embedded directly in the staging SQL script).
-- This makes staging refresh part of the orchestrated pipeline, rather
-- than a separate manual script run before CALL p_load_all().


CREATE OR REPLACE PROCEDURE bl_cl.p_load_staging()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows_us   INT;
    v_rows_intl INT;
BEGIN
    -- country lookup must be current before SRC is rebuilt from it
    CALL bl_cl.p_load_lkp_countries();

    TRUNCATE sa_us_sales.src_us_sales;
    INSERT INTO sa_us_sales.src_us_sales
    SELECT DISTINCT e.*,
           COALESCE(lc.std_country_name, e.cust_country) AS cust_country_std
    FROM sa_us_sales.ext_us_sales e
    LEFT JOIN bl_cl.lkp_countries lc ON lc.raw_country_name = e.cust_country;
    GET DIAGNOSTICS v_rows_us = ROW_COUNT;

    TRUNCATE sa_intl_sales.src_intl_sales;
    INSERT INTO sa_intl_sales.src_intl_sales
    SELECT DISTINCT e.*,
           COALESCE(lc.std_country_name, e.cust_country) AS cust_country_std
    FROM sa_intl_sales.ext_intl_sales e
    LEFT JOIN bl_cl.lkp_countries lc ON lc.raw_country_name = e.cust_country;
    GET DIAGNOSTICS v_rows_intl = ROW_COUNT;

    CALL bl_cl.p_log_insert('bl_cl.p_load_staging', 'sa_us_sales.src_us_sales / sa_intl_sales.src_intl_sales',
                            v_rows_us + v_rows_intl, 'SUCCESS',
                            format('US: %s rows, INTL: %s rows loaded into SRC.', v_rows_us, v_rows_intl));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_staging', NULL, 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
