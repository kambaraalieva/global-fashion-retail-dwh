-- Task 7 — BL_DM layer, DDL.
-- Star schema built on top of BL_3NF: 5 DIM_ tables + 1 FCT_ table
-- NULLs are replaced with placeholders everywhere: text = 'n. a.', numbers = -1,
-- dates = 1900-01-01. Default row uses surr id -1 (dates use 1990-01-01 per spec).

BEGIN;

CREATE SCHEMA IF NOT EXISTS bl_dm;

-- One sequence per surrogate key (start at 1, so -1 stays free for default row).
CREATE SEQUENCE IF NOT EXISTS bl_dm.seq_dim_customers      START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_dm.seq_dim_products       START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_dm.seq_dim_stores         START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_dm.seq_dim_employees_scd  START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_dm.seq_fct_sales_dd       START WITH 1;

-- DIM_CUSTOMERS [SCD1]. Loaded from CE_CUSTOMERS.
CREATE TABLE IF NOT EXISTS bl_dm.dim_customers (
    customer_surr_id    BIGINT        NOT NULL DEFAULT nextval('bl_dm.seq_dim_customers'),
    customer_src_id     VARCHAR(50)   NOT NULL,
    cust_name           VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    cust_city           VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    cust_country        VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    cust_email          VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    cust_phone          VARCHAR(50)   NOT NULL DEFAULT 'n. a.',
    cust_gender         VARCHAR(20)   NOT NULL DEFAULT 'n. a.',
    cust_date_of_birth  DATE          NOT NULL DEFAULT DATE '1900-01-01',
    cust_job_title      VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    insert_dt           DATE          NOT NULL,
    update_dt           DATE          NOT NULL,
    source_system       VARCHAR(100)  NOT NULL,
    source_entity       VARCHAR(100)  NOT NULL,
    CONSTRAINT pk_dim_customers PRIMARY KEY (customer_surr_id),
    CONSTRAINT uq_dim_customers UNIQUE (source_system, customer_src_id)
);

-- DIM_PRODUCTS [SCD1]. Flattened from CE_PRODUCTS + CE_PRODUCT_SUBCATEGORIES
-- + CE_PRODUCT_CATEGORIES into one wide table (three 3NF tables become one).
CREATE TABLE IF NOT EXISTS bl_dm.dim_products (
    product_surr_id       BIGINT        NOT NULL DEFAULT nextval('bl_dm.seq_dim_products'),
    product_src_id        VARCHAR(50)   NOT NULL,
    prod_description      VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    prod_color_variant    VARCHAR(50)   NOT NULL DEFAULT 'n. a.',
    prod_unit_cost_ratio  FLOAT         NOT NULL DEFAULT -1,
    prod_price_tier       VARCHAR(50)   NOT NULL DEFAULT 'n. a.',
    prod_subcategory_id   BIGINT        NOT NULL DEFAULT -1,
    prod_subcategory_name VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    prod_category_id      BIGINT        NOT NULL DEFAULT -1,
    prod_category_name    VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    insert_dt             DATE          NOT NULL,
    update_dt             DATE          NOT NULL,
    source_system         VARCHAR(100)  NOT NULL,
    source_entity         VARCHAR(100)  NOT NULL,
    CONSTRAINT pk_dim_products PRIMARY KEY (product_surr_id),
    CONSTRAINT uq_dim_products UNIQUE (source_system, product_src_id)
);

-- DIM_STORES [SCD1]. Loaded from CE_STORES.
CREATE TABLE IF NOT EXISTS bl_dm.dim_stores (
    store_surr_id       BIGINT        NOT NULL DEFAULT nextval('bl_dm.seq_dim_stores'),
    store_src_id        VARCHAR(50)   NOT NULL,
    store_name          VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    store_city          VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    store_country       VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    store_zip_code      VARCHAR(20)   NOT NULL DEFAULT 'n. a.',
    store_latitude      FLOAT         NOT NULL DEFAULT -1,
    store_longitude     FLOAT         NOT NULL DEFAULT -1,
    store_num_employees INT           NOT NULL DEFAULT -1,
    insert_dt           DATE          NOT NULL,
    update_dt           DATE          NOT NULL,
    source_system       VARCHAR(100)  NOT NULL,
    source_entity       VARCHAR(100)  NOT NULL,
    CONSTRAINT pk_dim_stores PRIMARY KEY (store_surr_id),
    CONSTRAINT uq_dim_stores UNIQUE (source_system, store_src_id)
);

-- DIM_EMPLOYEES_SCD [SCD2]. Loaded from CE_EMPLOYEES_SCD, keeps full history.
-- Holds STORE_SURR_ID (a bigint link to DIM_STORES, resolved at load time).
CREATE TABLE IF NOT EXISTS bl_dm.dim_employees_scd (
    employee_surr_id    BIGINT        NOT NULL DEFAULT nextval('bl_dm.seq_dim_employees_scd'),
    employee_src_id     VARCHAR(50)   NOT NULL,
    store_surr_id       BIGINT        NOT NULL DEFAULT -1,
    emp_name            VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    emp_position        VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    emp_hire_date       DATE          NOT NULL DEFAULT DATE '1900-01-01',
    emp_email           VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    emp_employment_type VARCHAR(50)   NOT NULL DEFAULT 'n. a.',
    emp_department      VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    start_dt            DATE          NOT NULL,
    end_dt              DATE          NOT NULL,
    is_active           VARCHAR(1)    NOT NULL,
    insert_dt           DATE          NOT NULL,
    source_system       VARCHAR(100)  NOT NULL,
    source_entity       VARCHAR(100)  NOT NULL,
    CONSTRAINT pk_dim_employees_scd PRIMARY KEY (employee_surr_id),
    CONSTRAINT ck_dim_employee_active CHECK (is_active IN ('Y', 'N'))
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_dim_employees_scd_active
    ON bl_dm.dim_employees_scd (source_system, employee_src_id)
    WHERE is_active = 'Y';

-- DIM_DATES and FCT_SALES_DD are defined in their own files:
--   bl_dm/tables/dim_dates.sql    (DATE key, generated calendar)
--   bl_dm/tables/fct_sales_dd.sql (partitioned by event_dt)

-- Default rows (surr id -1). NOT EXISTS makes this rerunnable. No fact default row.

INSERT INTO bl_dm.dim_customers
    (customer_surr_id, customer_src_id, cust_name, cust_city, cust_country, cust_email,
     cust_phone, cust_gender, cust_date_of_birth, cust_job_title,
     insert_dt, update_dt, source_system, source_entity)
SELECT -1, 'n. a.', 'n. a.', 'n. a.', 'n. a.', 'n. a.',
       'n. a.', 'n. a.', DATE '1900-01-01', 'n. a.',
       DATE '1900-01-01', DATE '1900-01-01', 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM bl_dm.dim_customers WHERE customer_surr_id = -1);

INSERT INTO bl_dm.dim_products
    (product_surr_id, product_src_id, prod_description, prod_color_variant, prod_unit_cost_ratio,
     prod_price_tier, prod_subcategory_id, prod_subcategory_name, prod_category_id, prod_category_name,
     insert_dt, update_dt, source_system, source_entity)
SELECT -1, 'n. a.', 'n. a.', 'n. a.', -1,
       'n. a.', -1, 'n. a.', -1, 'n. a.',
       DATE '1900-01-01', DATE '1900-01-01', 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM bl_dm.dim_products WHERE product_surr_id = -1);

INSERT INTO bl_dm.dim_stores
    (store_surr_id, store_src_id, store_name, store_city, store_country, store_zip_code,
     store_latitude, store_longitude, store_num_employees,
     insert_dt, update_dt, source_system, source_entity)
SELECT -1, 'n. a.', 'n. a.', 'n. a.', 'n. a.', 'n. a.',
       -1, -1, -1,
       DATE '1900-01-01', DATE '1900-01-01', 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM bl_dm.dim_stores WHERE store_surr_id = -1);

INSERT INTO bl_dm.dim_employees_scd
    (employee_surr_id, employee_src_id, store_surr_id, emp_name, emp_position, emp_hire_date,
     emp_email, emp_employment_type, emp_department, start_dt, end_dt, is_active,
     insert_dt, source_system, source_entity)
SELECT -1, 'n. a.', -1, 'n. a.', 'n. a.', DATE '1900-01-01',
       'n. a.', 'n. a.', 'n. a.', DATE '1990-01-01', DATE '9999-12-31', 'Y',
       DATE '1900-01-01', 'MANUAL', 'MANUAL'
WHERE NOT EXISTS (SELECT 1 FROM bl_dm.dim_employees_scd WHERE employee_surr_id = -1);

COMMIT;