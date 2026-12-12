CREATE UNIQUE INDEX IF NOT EXISTS uq_mv_sales_monthly
    ON bl_dm.mv_sales_monthly (sales_month, prod_category_name, store_country);

-- Refresh procedure (CONCURRENTLY needs the unique index above).;
