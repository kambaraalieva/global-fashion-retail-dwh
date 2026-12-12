-- Indexes on the partitioned fact table. Created on the parent, so every
-- monthly partition attached later inherits them automatically.

CREATE INDEX IF NOT EXISTS ix_fct_customer ON bl_dm.fct_sales_dd (customer_surr_id);
CREATE INDEX IF NOT EXISTS ix_fct_product  ON bl_dm.fct_sales_dd (product_surr_id);
CREATE INDEX IF NOT EXISTS ix_fct_store    ON bl_dm.fct_sales_dd (store_surr_id);
CREATE INDEX IF NOT EXISTS ix_fct_employee ON bl_dm.fct_sales_dd (employee_surr_id);
CREATE INDEX IF NOT EXISTS ix_fct_date     ON bl_dm.fct_sales_dd (event_dt);
