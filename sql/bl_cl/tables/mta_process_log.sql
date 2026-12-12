-- ---------------------------------------------------------------------------
-- Logging
-- ---------------------------------------------------------------------------


CREATE TABLE IF NOT EXISTS bl_cl.mta_process_log (
    log_id          BIGINT GENERATED ALWAYS AS IDENTITY,
    log_datetime    TIMESTAMP    NOT NULL DEFAULT clock_timestamp(),
    procedure_name  VARCHAR(100) NOT NULL,
    target_table    VARCHAR(100),
    rows_affected   INT          NOT NULL DEFAULT 0,
    log_status      VARCHAR(10)  NOT NULL,
    log_message     TEXT,
    error_code      VARCHAR(10),
    CONSTRAINT pk_mta_process_log PRIMARY KEY (log_id),
    CONSTRAINT ck_mta_process_log_status CHECK (log_status IN ('SUCCESS', 'ERROR'))
);
