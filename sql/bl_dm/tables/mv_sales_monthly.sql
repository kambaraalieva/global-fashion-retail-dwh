-- Materialized view - monthly sales summary for reporting, built on the DM fact.
-- Refreshed by its own procedure after the fact load.

CREATE MATERIALIZED VIEW IF NOT EXISTS bl_dm.mv_sales_monthly AS
SELECT date_trunc('month', f.event_dt)::DATE AS sales_month,
       p.prod_category_name,
       s.store_country,
       COUNT(*)                       AS sales_count,
       SUM(f.fct_gross_sales_amt)     AS gross_sales,
       SUM(f.fct_net_sales_amt)       AS net_sales,
       SUM(f.fct_margin_amt)          AS margin,
       ROUND(AVG(f.fct_margin_pct)::numeric, 2) AS avg_margin_pct
FROM bl_dm.fct_sales_dd f
JOIN bl_dm.dim_products p ON p.product_surr_id = f.product_surr_id
JOIN bl_dm.dim_stores   s ON s.store_surr_id   = f.store_surr_id
GROUP BY 1, 2, 3
WITH NO DATA;
