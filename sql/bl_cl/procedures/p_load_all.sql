-- Capstone master procedure - one call to run the entire pipeline in order:
-- BL_3NF dimensions -> BL_DM dimensions -> facts (3NF incremental + DM
-- rolling window + materialized view refresh). Each stage already has its
-- own logging and EXCEPTION block (see homework7/8/9); this just chains
-- them and adds one top-level log line for the whole run.
--
-- Depends on: homework7_loading_3nf.sql, homework8_loading_dm.sql,
-- homework9_loading_facts.sql already run once (procedures/objects exist).


CREATE OR REPLACE PROCEDURE bl_cl.p_load_all(
    p_end_month DATE DEFAULT DATE '2025-03-01',
    p_months    INT  DEFAULT 3
)
LANGUAGE plpgsql
AS $$
BEGIN
    CALL bl_cl.p_load_staging();
    CALL bl_cl.p_seed_default_rows();
    CALL bl_cl.p_load_bl_3nf();
    CALL bl_cl.p_load_bl_dm();
    CALL bl_cl.p_load_facts(p_end_month, p_months);
    CALL bl_cl.p_run_all_tests();

    CALL bl_cl.p_log_insert('bl_cl.p_load_all', NULL, 0, 'SUCCESS',
                            'Full pipeline (staging -> 3NF -> DM -> facts -> tests) completed.');
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_load_all', NULL, 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
