-- =====================================================================
-- 02_business_questions.sql  -  Labs 4, 12, 13, 14, 15
-- Answers the business questions from the Business Template.
-- Full history lives in bl_3nf.ce_sales; bl_dm.fct_sales_dd holds the
-- rolling window of recent months used by BI.
-- =====================================================================

-- Q1. Lab 4/12 - Which recent transactions lost money? (WHERE, ORDER BY, LIMIT)
SELECT f.event_dt, f.sale_src_id, p.prod_description, s.store_country,
       f.fct_net_sales_amt, f.fct_cost_amt, f.fct_margin_amt
FROM bl_dm.fct_sales_dd f
JOIN bl_dm.dim_products p ON p.product_surr_id = f.product_surr_id
JOIN bl_dm.dim_stores   s ON s.store_surr_id   = f.store_surr_id
WHERE f.fct_margin_amt < 0
ORDER BY f.fct_margin_amt
LIMIT 10;

-- Q2. Lab 13/14 - Which product subcategories lose money overall, by country?
--     (multi-table JOIN, GROUP BY, HAVING)
SELECT s.store_country,
       p.prod_category_name,
       p.prod_subcategory_name,
       COUNT(*)                            AS lines,
       ROUND(SUM(f.fct_net_sales_amt)::numeric, 2) AS net_sales,
       ROUND(SUM(f.fct_margin_amt)::numeric, 2)    AS margin
FROM bl_dm.fct_sales_dd f
JOIN bl_dm.dim_products p ON p.product_surr_id = f.product_surr_id
JOIN bl_dm.dim_stores   s ON s.store_surr_id   = f.store_surr_id
GROUP BY s.store_country, p.prod_category_name, p.prod_subcategory_name
HAVING SUM(f.fct_margin_amt) < 0
ORDER BY margin;

-- Q3. Lab 13/15 - Does the Budget / Mid-range / Premium strategy perform
--     the same in every market? (aggregates + window function share of total)
SELECT s.store_country,
       p.prod_price_tier,
       ROUND(SUM(f.fct_net_sales_amt)::numeric, 2)          AS net_sales,
       ROUND(AVG(f.fct_margin_pct)::numeric, 2)             AS avg_margin_pct,
       ROUND((100 * SUM(f.fct_net_sales_amt)
              / NULLIF(SUM(SUM(f.fct_net_sales_amt)) OVER (PARTITION BY s.store_country), 0))::numeric, 1)
                                                            AS pct_of_country_sales
FROM bl_dm.fct_sales_dd f
JOIN bl_dm.dim_products p ON p.product_surr_id = f.product_surr_id
JOIN bl_dm.dim_stores   s ON s.store_surr_id   = f.store_surr_id
WHERE p.prod_price_tier <> 'n.a.'
GROUP BY s.store_country, p.prod_price_tier
ORDER BY s.store_country, p.prod_price_tier;

-- Q4. Lab 15 - Are stores adequately staffed for their sales volume?
--     (CTE + window RANK)
WITH store_sales AS (
    SELECT s.store_name, s.store_country, s.store_num_employees,
           SUM(f.fct_net_sales_amt) AS net_sales
    FROM bl_dm.fct_sales_dd f
    JOIN bl_dm.dim_stores s ON s.store_surr_id = f.store_surr_id
    WHERE s.store_num_employees > 0
    GROUP BY s.store_name, s.store_country, s.store_num_employees
)
SELECT store_name, store_country, store_num_employees,
       ROUND(net_sales::numeric, 2)                              AS net_sales,
       ROUND((net_sales / store_num_employees)::numeric, 2)      AS sales_per_employee,
       RANK() OVER (ORDER BY net_sales / store_num_employees DESC) AS workload_rank
FROM store_sales
ORDER BY workload_rank;

-- Q5. Lab 15 - Seasonal demand and year-over-year trend across ALL markets
--     (full history in 3NF; CTE + LAG window function)
WITH monthly AS (
    SELECT date_trunc('month', date_surr_id)::DATE AS sales_month,
           SUM(net_sales_amount)                   AS net_sales
    FROM bl_3nf.ce_sales
    GROUP BY 1
)
SELECT sales_month,
       ROUND(net_sales::numeric, 2) AS net_sales,
       ROUND(LAG(net_sales, 12) OVER (ORDER BY sales_month)::numeric, 2) AS same_month_last_year,
       ROUND((100 * (net_sales - LAG(net_sales, 12) OVER (ORDER BY sales_month))
              / NULLIF(LAG(net_sales, 12) OVER (ORDER BY sales_month), 0))::numeric, 1) AS yoy_growth_pct
FROM monthly
ORDER BY sales_month;

-- Q6. Lab 15 - Top 3 products per category (subquery + ROW_NUMBER)
SELECT prod_category_name, prod_description, net_sales
FROM (
    SELECT p.prod_category_name, p.prod_description,
           ROUND(SUM(f.fct_net_sales_amt)::numeric, 2) AS net_sales,
           ROW_NUMBER() OVER (PARTITION BY p.prod_category_name
                              ORDER BY SUM(f.fct_net_sales_amt) DESC) AS rn
    FROM bl_dm.fct_sales_dd f
    JOIN bl_dm.dim_products p ON p.product_surr_id = f.product_surr_id
    GROUP BY p.prod_category_name, p.prod_description
) ranked
WHERE rn <= 3
ORDER BY prod_category_name, net_sales DESC;

-- Q7. Lab 14 - US vs International customer data quality (LEFT JOIN + CASE)
SELECT c.source_system,
       COUNT(*)                                                    AS customers,
       COUNT(*) FILTER (WHERE c.cust_email <> 'n.a.')             AS with_email,
       COUNT(*) FILTER (WHERE c.cust_date_of_birth > DATE '1900-01-01') AS with_birth_date
FROM bl_dm.dim_customers c
WHERE c.customer_surr_id <> -1
GROUP BY c.source_system;
