-- Rebuild fct_sales_dd as PARTITIONED (was plain). PK must include the
-- partition key -> (source_system, sale_src_id, event_dt). 4 FKs recreated.
-- Create the partitioned fact table only if it does not exist, so a rerun in a
-- deployment does not drop loaded data. To rebuild deliberately, drop it manually.

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'bl_dm' AND c.relname = 'fct_sales_dd'
    ) THEN
        CREATE TABLE bl_dm.fct_sales_dd
(
    event_dt            DATE          NOT NULL,
    customer_surr_id    BIGINT        NOT NULL,
    product_surr_id     BIGINT        NOT NULL,
    store_surr_id       BIGINT        NOT NULL,
    employee_surr_id    BIGINT        NOT NULL,
    sale_src_id         VARCHAR(50)   NOT NULL,
    fct_gross_sales_amt DOUBLE PRECISION,
    fct_net_sales_amt   DOUBLE PRECISION,
    fct_cost_amt        DOUBLE PRECISION,
    fct_margin_amt      DOUBLE PRECISION,
    fct_discount_amt    DOUBLE PRECISION,
    fct_margin_pct      DOUBLE PRECISION,
    insert_dt           DATE          NOT NULL,
    update_dt           DATE          NOT NULL,
    source_system       VARCHAR(100)  NOT NULL,
    source_entity       VARCHAR(100)  NOT NULL,
    CONSTRAINT pk_fct_sales_dd PRIMARY KEY (source_system, sale_src_id, event_dt),
    CONSTRAINT fk_fct_customer FOREIGN KEY (customer_surr_id) REFERENCES bl_dm.dim_customers(customer_surr_id),
    CONSTRAINT fk_fct_product  FOREIGN KEY (product_surr_id)  REFERENCES bl_dm.dim_products(product_surr_id),
    CONSTRAINT fk_fct_store    FOREIGN KEY (store_surr_id)    REFERENCES bl_dm.dim_stores(store_surr_id),
    CONSTRAINT fk_fct_date     FOREIGN KEY (event_dt)         REFERENCES bl_dm.dim_dates(date_surr_id)
)
PARTITION BY RANGE (event_dt);
    END IF;
END $$;


-- 3NF FACT - ce_sales, incremental, line grain.;
