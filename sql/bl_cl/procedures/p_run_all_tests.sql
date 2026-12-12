-- Test runner: reads every active test row-by-row (cursor), executes its
-- SQL dynamically (EXECUTE) into a single value, compares to expected,
-- and logs the outcome. Meets requirement #10 (cursor + EXECUTE) and the
-- optional monitoring requirement at the same time.

CREATE OR REPLACE PROCEDURE bl_cl.p_run_all_tests()
LANGUAGE plpgsql
AS $$
DECLARE
    v_cur      CURSOR FOR SELECT test_id, test_name, test_sql, expected_value
                          FROM bl_cl.mta_test_queries WHERE is_active = 'Y';
    v_rec      RECORD;
    v_actual   INT;
    v_passed   BOOLEAN;
    v_failures INT := 0;
BEGIN
    TRUNCATE bl_cl.mta_test_results;

    OPEN v_cur;
    LOOP
        FETCH v_cur INTO v_rec;
        EXIT WHEN NOT FOUND;

        BEGIN
            EXECUTE v_rec.test_sql INTO v_actual;
            v_passed := (v_actual = v_rec.expected_value);

            INSERT INTO bl_cl.mta_test_results
                (test_id, test_name, actual_value, expected_value, passed)
            VALUES (v_rec.test_id, v_rec.test_name, v_actual, v_rec.expected_value, v_passed);

            IF NOT v_passed THEN
                v_failures := v_failures + 1;
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                INSERT INTO bl_cl.mta_test_results
                    (test_id, test_name, expected_value, passed, error_message)
                VALUES (v_rec.test_id, v_rec.test_name, v_rec.expected_value, FALSE, SQLERRM);
                v_failures := v_failures + 1;
        END;
    END LOOP;
    CLOSE v_cur;

    CALL bl_cl.p_log_insert('bl_cl.p_run_all_tests', 'bl_cl.mta_test_results',
                            v_failures, CASE WHEN v_failures = 0 THEN 'SUCCESS' ELSE 'ERROR' END,
                            format('%s test(s) failed out of all active tests.', v_failures));
EXCEPTION
    WHEN OTHERS THEN
        CALL bl_cl.p_log_insert('bl_cl.p_run_all_tests', NULL, 0, 'ERROR', SQLERRM, SQLSTATE);
        RAISE;
END;
$$;
