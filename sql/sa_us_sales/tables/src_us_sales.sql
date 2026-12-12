-- src = ext columns + one reconciliation column (cust_country_std), SCD type 0

CREATE TABLE IF NOT EXISTS sa_us_sales.src_us_sales (
    LIKE sa_us_sales.ext_us_sales
);


ALTER TABLE sa_us_sales.src_us_sales
    ADD COLUMN IF NOT EXISTS cust_country_std varchar(500);
