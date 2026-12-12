CREATE FOREIGN TABLE IF NOT EXISTS sa_us_sales.ext_us_sales (
    invoice_id varchar(500), line_number varchar(500), customer_id varchar(500),
    product_id varchar(500), transaction_size varchar(500), transaction_color varchar(500),
    transaction_unit_price varchar(500), transaction_quantity varchar(500),
    transaction_date varchar(500), transaction_discount varchar(500), line_total varchar(500),
    store_id varchar(500), employee_id varchar(500), currency varchar(500),
    currency_symbol varchar(500), sku varchar(500), transaction_type varchar(500),
    payment_method varchar(500), invoice_total varchar(500), gross_sales_amount varchar(500),
    net_sales_amount varchar(500), cost_amount varchar(500), margin_amount varchar(500),
    cust_name varchar(500), cust_email varchar(500), cust_phone varchar(500),
    cust_city varchar(500), cust_country varchar(500), cust_gender varchar(500),
    cust_date_of_birth varchar(500), cust_job_title varchar(500), prod_category varchar(500),
    prod_subcategory varchar(500), prod_description varchar(500), color_product varchar(500),
    prod_unit_cost_ratio varchar(500), prod_price_tier varchar(500), store_city varchar(500),
    store_name varchar(500), store_num_employees varchar(500), store_zip_code varchar(500),
    store_latitude varchar(500), store_longitude varchar(500), emp_store_id varchar(500),
    emp_name varchar(500), emp_position varchar(500), emp_hire_date varchar(500),
    emp_email varchar(500), emp_employment_type varchar(500), emp_department varchar(500),
    date_id varchar(500), full_date varchar(500), day varchar(500), day_name varchar(500),
    day_of_week varchar(500), month varchar(500), month_name varchar(500), quarter varchar(500),
    year varchar(500), is_weekend varchar(500)
)
SERVER srv_files
OPTIONS (
    filename '/Library/PostgreSQL/18/dwh_data/dataset_source1_US.csv',
    format 'csv', header 'true', delimiter ',', encoding 'UTF8'
);

-- src = ext columns + one reconciliation column (cust_country_std), SCD type 0;
