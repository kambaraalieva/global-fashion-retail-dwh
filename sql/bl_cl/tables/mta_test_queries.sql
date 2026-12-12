-- Optional capstone requirement: monitoring via a table of test SQLs +
-- a procedure that executes them all dynamically and records results.
-- Each test query must return a single integer (a count); expected_value
-- is what a healthy pipeline should produce (almost always 0, e.g.
-- "0 duplicate rows" or "0 rows missing from the business layer").


-- Stores the test definitions themselves, as data (not hardcoded SQL).

CREATE TABLE IF NOT EXISTS bl_cl.mta_test_queries (
    test_id       SERIAL PRIMARY KEY,
    test_name     VARCHAR(200) NOT NULL,
    test_sql      TEXT         NOT NULL,   -- must return exactly one integer
    expected_value INT         NOT NULL DEFAULT 0,
    is_active     CHAR(1)      NOT NULL DEFAULT 'Y'
);

-- Stores the outcome of every test run, so history isn't lost between runs.;
