-- Stores the outcome of every test run, so history isn't lost between runs.

CREATE TABLE IF NOT EXISTS bl_cl.mta_test_results (
    result_id     BIGSERIAL PRIMARY KEY,
    test_id       INT REFERENCES bl_cl.mta_test_queries(test_id),
    test_name     VARCHAR(200) NOT NULL,
    run_datetime  TIMESTAMP    NOT NULL DEFAULT clock_timestamp(),
    actual_value  INT,
    expected_value INT,
    passed        BOOLEAN,
    error_message TEXT
);
