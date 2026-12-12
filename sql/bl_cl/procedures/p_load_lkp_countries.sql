CREATE OR REPLACE PROCEDURE bl_cl.p_load_lkp_countries()
LANGUAGE plpgsql
AS $$
DECLARE
    v_rows INT;
BEGIN
    TRUNCATE bl_cl.lkp_countries;

    INSERT INTO bl_cl.lkp_countries (raw_country_name, std_country_name)
    SELECT DISTINCT raw_country,
        CASE raw_country
            WHEN '中国' THEN 'China'
            WHEN 'España' THEN 'Spain'
            WHEN 'Deutschland' THEN 'Germany'
            ELSE raw_country
        END
    FROM (
        SELECT cust_country AS raw_country
        FROM sa_us_sales.ext_us_sales
        WHERE cust_country IS NOT NULL AND cust_country <> ''
        UNION
        SELECT cust_country
        FROM sa_intl_sales.ext_intl_sales
        WHERE cust_country IS NOT NULL AND cust_country <> ''
    ) all_countries;

    GET DIAGNOSTICS v_rows = ROW_COUNT;
    CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_countries', 'bl_cl.lkp_countries', v_rows, 'SUCCESS',
                            format('%s distinct country values reconciled.', v_rows));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_lkp_countries', NULL, 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
-- P_LOAD_STAGING — rebuilds SRC from EXT for both sources, using the
-- lkp_countries lookup table for country name reconciliation (replacing
-- the previous hardcoded CASE embedded directly in the staging SQL script).
-- This makes staging refresh part of the orchestrated pipeline, rather
-- than a separate manual script run before CALL p_load_all().;
