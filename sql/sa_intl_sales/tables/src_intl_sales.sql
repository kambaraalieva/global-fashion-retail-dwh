CREATE TABLE IF NOT EXISTS sa_intl_sales.src_intl_sales (
    LIKE sa_intl_sales.ext_intl_sales
);


ALTER TABLE sa_intl_sales.src_intl_sales
    ADD COLUMN IF NOT EXISTS cust_country_std varchar(500);
