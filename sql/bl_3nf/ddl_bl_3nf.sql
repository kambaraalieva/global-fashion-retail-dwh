DROP SCHEMA IF EXISTS bl_3nf CASCADE;
DROP SCHEMA IF EXISTS bl_cl  CASCADE;


-- Task 6 — BL_3NF layer, DDL.  (revised per review)
-- Review fixes applied:
--   (1) Source triplet is now used in FULL in every source-specific unique
--       constraint/index: (source_system, source_entity, source_id).
--   (2) A BL_CL cleansing layer is added. Cross-source deduplication of the
--       conformed dimensions (categories, subcategories, products, dates) now
--       happens in bl_cl.lkp_* tables, so BL_3NF loads an already-merged feed
--       instead of doing the cross-source UNION/DISTINCT itself.
--
-- Placeholder rule unchanged: dimension attribute columns are NOT NULL and
-- carry a placeholder instead of NULL: numbers = -1, text = 'n. a.',
-- source system/entity = 'MANUAL', dates = 1900-01-01, SCD2 start = 1990-01-01,
-- SCD2 end = 9999-12-31. Fact measures stay nullable; fact FKs fall back to -1.

BEGIN;

CREATE SCHEMA IF NOT EXISTS bl_3nf;

-- ---------------------------------------------------------------------------
-- BL_CL — cleansing layer.
-- Holds the cross-source-merged, deduplicated feed for the CONFORMED
-- dimensions only (product hierarchy + calendar). Columns are text, as they
-- arrive from the source; BL_3NF applies the casts/placeholders on load.
-- These tables are rebuilt (TRUNCATE + INSERT) by the DML each run.
-- ---------------------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS bl_cl;

CREATE TABLE IF NOT EXISTS bl_cl.lkp_product_categories (
    prod_category  TEXT,
    src_system     TEXT,
    src_entity     TEXT
);

CREATE TABLE IF NOT EXISTS bl_cl.lkp_product_subcategories (
    prod_subcategory TEXT,
    prod_category    TEXT,
    src_system       TEXT,
    src_entity       TEXT
);

CREATE TABLE IF NOT EXISTS bl_cl.lkp_products (
    product_id           TEXT,
    prod_subcategory     TEXT,
    prod_description     TEXT,
    color_product        TEXT,
    prod_unit_cost_ratio TEXT,
    prod_price_tier      TEXT,
    src_system           TEXT,
    src_entity           TEXT
);

CREATE TABLE IF NOT EXISTS bl_cl.lkp_dates (
    date_id      TEXT,
    full_date    TEXT,
    day          TEXT,
    day_name     TEXT,
    day_of_week  TEXT,
    month        TEXT,
    month_name   TEXT,
    quarter      TEXT,
    year         TEXT,
    is_weekend   TEXT,
    src_system   TEXT,
    src_entity   TEXT
);

-- ---------------------------------------------------------------------------
-- Sequences. One per surrogate key. Start at 1 so -1 stays free for defaults.
-- ---------------------------------------------------------------------------
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_customers             START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_product_categories    START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_product_subcategories START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_products              START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_stores                START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_employees_scd         START WITH 1;
CREATE SEQUENCE IF NOT EXISTS bl_3nf.seq_ce_sales                 START WITH 1;

-- Customers (SCD1, source-specific). Kept per source, so the uniqueness is the
-- FULL source triplet. Fields the INTL source lacks get the placeholder.
CREATE TABLE IF NOT EXISTS bl_3nf.ce_customers (
    customer_id         INT           NOT NULL DEFAULT nextval('bl_3nf.seq_ce_customers'),
    customer_src_id     VARCHAR(50)   NOT NULL,
    cust_name           VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    cust_email          VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    cust_phone          VARCHAR(50)   NOT NULL DEFAULT 'n. a.',
    cust_city           VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    cust_country        VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    cust_gender         VARCHAR(20)   NOT NULL DEFAULT 'n. a.',
    cust_date_of_birth  DATE          NOT NULL DEFAULT DATE '1900-01-01',
    cust_job_title      VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    source_system       VARCHAR(50)   NOT NULL,
    source_entity       VARCHAR(100)  NOT NULL,
    source_id           VARCHAR(50)   NOT NULL,
    insert_dt           DATE          NOT NULL,
    update_dt           DATE          NOT NULL,
    CONSTRAINT pk_ce_customers PRIMARY KEY (customer_id),
    CONSTRAINT uq_ce_customers UNIQUE (source_system, source_entity, source_id)
);

-- Product categories (SCD1, CONFORMED). Merged across sources in BL_CL, so the
-- natural key (category text) alone is unique here.
CREATE TABLE IF NOT EXISTS bl_3nf.ce_product_categories (
    category_id     INT           NOT NULL DEFAULT nextval('bl_3nf.seq_ce_product_categories'),
    category_src_id VARCHAR(50)   NOT NULL,
    category_name   VARCHAR(50)   NOT NULL DEFAULT 'n. a.',
    source_system   VARCHAR(50)   NOT NULL,
    source_entity   VARCHAR(100)  NOT NULL,
    source_id       VARCHAR(50)   NOT NULL,
    insert_dt       DATE          NOT NULL,
    update_dt       DATE          NOT NULL,
    CONSTRAINT pk_ce_product_categories PRIMARY KEY (category_id),
    CONSTRAINT uq_ce_product_categories UNIQUE (category_src_id)
);

-- Product subcategories (SCD1, CONFORMED). Merged in BL_CL; unique on
-- subcategory + parent category.
CREATE TABLE IF NOT EXISTS bl_3nf.ce_product_subcategories (
    subcategory_id     INT           NOT NULL DEFAULT nextval('bl_3nf.seq_ce_product_subcategories'),
    subcategory_src_id VARCHAR(100)  NOT NULL,
    subcategory_name   VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    category_id        INT           NOT NULL DEFAULT -1,
    source_system      VARCHAR(50)   NOT NULL,
    source_entity      VARCHAR(100)  NOT NULL,
    source_id          VARCHAR(100)  NOT NULL,
    insert_dt          DATE          NOT NULL,
    update_dt          DATE          NOT NULL,
    CONSTRAINT pk_ce_product_subcategories PRIMARY KEY (subcategory_id),
    CONSTRAINT uq_ce_product_subcategories UNIQUE (subcategory_src_id, category_id),
    CONSTRAINT fk_subcat_category FOREIGN KEY (category_id)
        REFERENCES bl_3nf.ce_product_categories (category_id)
);

-- Products (SCD1, CONFORMED). Same catalog in both sources; merged in BL_CL so
-- one product = one row. Natural key (product id) is unique.
CREATE TABLE IF NOT EXISTS bl_3nf.ce_products (
    product_id           INT           NOT NULL DEFAULT nextval('bl_3nf.seq_ce_products'),
    product_src_id       VARCHAR(50)   NOT NULL,
    subcategory_id       INT           NOT NULL DEFAULT -1,
    prod_description     VARCHAR(500)  NOT NULL DEFAULT 'n. a.',
    prod_color_variant   VARCHAR(50)   NOT NULL DEFAULT 'n. a.',
    prod_unit_cost_ratio NUMERIC(5,4)  NOT NULL DEFAULT -1,
    prod_price_tier      VARCHAR(20)   NOT NULL DEFAULT 'n. a.',
    source_system        VARCHAR(50)   NOT NULL,
    source_entity        VARCHAR(100)  NOT NULL,
    source_id            VARCHAR(50)   NOT NULL,
    insert_dt            DATE          NOT NULL,
    update_dt            DATE          NOT NULL,
    CONSTRAINT pk_ce_products PRIMARY KEY (product_id),
    CONSTRAINT uq_ce_products UNIQUE (product_src_id),
    CONSTRAINT fk_product_subcategory FOREIGN KEY (subcategory_id)
        REFERENCES bl_3nf.ce_product_subcategories (subcategory_id)
);

-- Stores (SCD1, source-specific). 35 stores across both sources, kept per
-- source, so uniqueness is the FULL triplet. INTL store country is derived in
-- the DML from the most common customer country per store.
CREATE TABLE IF NOT EXISTS bl_3nf.ce_stores (
    store_id            INT           NOT NULL DEFAULT nextval('bl_3nf.seq_ce_stores'),
    store_src_id        VARCHAR(50)   NOT NULL,
    store_name          VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    store_city          VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    store_country       VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    store_zip_code      VARCHAR(20)   NOT NULL DEFAULT 'n. a.',
    store_latitude      NUMERIC(9,6)  NOT NULL DEFAULT -1,
    store_longitude     NUMERIC(9,6)  NOT NULL DEFAULT -1,
    store_num_employees INT           NOT NULL DEFAULT -1,
    source_system       VARCHAR(50)   NOT NULL,
    source_entity       VARCHAR(100)  NOT NULL,
    source_id           VARCHAR(50)   NOT NULL,
    insert_dt           DATE          NOT NULL,
    update_dt           DATE          NOT NULL,
    CONSTRAINT pk_ce_stores PRIMARY KEY (store_id),
    CONSTRAINT uq_ce_stores UNIQUE (source_system, source_entity, source_id)
);

-- Employees (SCD2, source-specific) — the only table that keeps history. The
-- partial unique index keeps one active row per employee, keyed on the FULL
-- source triplet. INTL supplies just store and name.
CREATE TABLE IF NOT EXISTS bl_3nf.ce_employees_scd (
    employee_id         INT           NOT NULL DEFAULT nextval('bl_3nf.seq_ce_employees_scd'),
    employee_src_id     VARCHAR(50)   NOT NULL,
    emp_store_id        INT           NOT NULL DEFAULT -1,
    emp_name            VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    emp_position        VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    emp_hire_date       DATE          NOT NULL DEFAULT DATE '1900-01-01',
    emp_email           VARCHAR(255)  NOT NULL DEFAULT 'n. a.',
    emp_employment_type VARCHAR(20)   NOT NULL DEFAULT 'n. a.',
    emp_department      VARCHAR(100)  NOT NULL DEFAULT 'n. a.',
    source_system       VARCHAR(50)   NOT NULL,
    source_entity       VARCHAR(100)  NOT NULL,
    source_id           VARCHAR(50)   NOT NULL,
    start_dt            DATE          NOT NULL,
    end_dt              DATE          NOT NULL,
    is_active           CHAR(1)       NOT NULL,
    insert_dt           DATE          NOT NULL,
    CONSTRAINT pk_ce_employees_scd PRIMARY KEY (employee_id),
    CONSTRAINT fk_employee_store FOREIGN KEY (emp_store_id)
        REFERENCES bl_3nf.ce_stores (store_id),
    CONSTRAINT ck_employee_active CHECK (is_active IN ('Y', 'N'))
);

-- One active row per employee, identified by the FULL source triplet.
CREATE UNIQUE INDEX IF NOT EXISTS uq_ce_employees_scd_active
    ON bl_3nf.ce_employees_scd (source_system, source_entity, source_id)
    WHERE is_active = 'Y';

-- Dates (SCD0, CONFORMED). Fixed calendar, merged across sources in BL_CL,
-- loaded once. Key is the date itself.
CREATE TABLE IF NOT EXISTS bl_3nf.ce_dates (
    date_surr_id    DATE          NOT NULL,
    date_src_id     VARCHAR(20)   NOT NULL DEFAULT 'n. a.',
    day_num         SMALLINT      NOT NULL DEFAULT -1,
    day_name        VARCHAR(20)   NOT NULL DEFAULT 'n. a.',
    day_of_week     SMALLINT      NOT NULL DEFAULT -1,
    month_num       SMALLINT      NOT NULL DEFAULT -1,
    month_name      VARCHAR(20)   NOT NULL DEFAULT 'n. a.',
    quarter         VARCHAR(5)    NOT NULL DEFAULT 'n. a.',
    year_num        SMALLINT      NOT NULL DEFAULT -1,
    is_weekend      BOOLEAN       NOT NULL DEFAULT FALSE,
    source_system   VARCHAR(50)   NOT NULL,
    source_entity   VARCHAR(100)  NOT NULL,
    source_id       VARCHAR(50)   NOT NULL,
    insert_dt       DATE          NOT NULL,
    CONSTRAINT pk_ce_dates PRIMARY KEY (date_surr_id)
);

-- Sales (fact, source-specific) — one row per invoice. Uniqueness is the FULL
-- source triplet. FKs never NULL (DML falls back to -1). Measures nullable.
CREATE TABLE IF NOT EXISTS bl_3nf.ce_sales (
    sale_id            BIGINT        NOT NULL DEFAULT nextval('bl_3nf.seq_ce_sales'),
    sale_src_id        VARCHAR(50)   NOT NULL,
    customer_id        INT           NOT NULL,
    product_id         INT           NOT NULL,
    store_id           INT           NOT NULL,
    employee_id        INT           NOT NULL,
    date_surr_id       DATE          NOT NULL,
    gross_sales_amount NUMERIC(12,2),
    net_sales_amount   NUMERIC(12,2),
    cost_amount        NUMERIC(12,2),
    margin_amount      NUMERIC(12,2),
    discount           NUMERIC(6,4),
    source_system      VARCHAR(50)   NOT NULL,
    source_entity      VARCHAR(100)  NOT NULL,
    source_id          VARCHAR(50)   NOT NULL,
    insert_dt          DATE          NOT NULL,
    CONSTRAINT pk_ce_sales PRIMARY KEY (sale_id),
    CONSTRAINT uq_ce_sales UNIQUE (source_system, source_entity, source_id),
    CONSTRAINT fk_sales_customer FOREIGN KEY (customer_id)  REFERENCES bl_3nf.ce_customers (customer_id),
    CONSTRAINT fk_sales_product  FOREIGN KEY (product_id)   REFERENCES bl_3nf.ce_products (product_id),
    CONSTRAINT fk_sales_store    FOREIGN KEY (store_id)     REFERENCES bl_3nf.ce_stores (store_id),
    CONSTRAINT fk_sales_date     FOREIGN KEY (date_surr_id) REFERENCES bl_3nf.ce_dates (date_surr_id)
);

CREATE INDEX IF NOT EXISTS ix_ce_sales_customer ON bl_3nf.ce_sales (customer_id);
CREATE INDEX IF NOT EXISTS ix_ce_sales_product  ON bl_3nf.ce_sales (product_id);
CREATE INDEX IF NOT EXISTS ix_ce_sales_store    ON bl_3nf.ce_sales (store_id);
CREATE INDEX IF NOT EXISTS ix_ce_sales_date     ON bl_3nf.ce_sales (date_surr_id);

-- ---------------------------------------------------------------------------
-- Default rows. One per dimension, id = -1. NOT EXISTS keeps this rerunnable.
-- ---------------------------------------------------------------------------
INSERT INTO bl_3nf.ce_customers
    (customer_id, customer_src_id, cust_name, cust_email, cust_phone, cust_city,
     cust_country, cust_gender, cust_date_of_birth, cust_job_title,
     source_system, source_entity, source_id, insert_dt, update_dt)
SELECT -1, 'n. a.', 'n. a.', 'n. a.', 'n. a.', 'n. a.',
       'n. a.', 'n. a.', DATE '1900-01-01', 'n. a.',
       'MANUAL', 'MANUAL', 'n. a.', DATE '1900-01-01', DATE '1900-01-01'
WHERE NOT EXISTS (SELECT 1 FROM bl_3nf.ce_customers WHERE customer_id = -1);

INSERT INTO bl_3nf.ce_product_categories
    (category_id, category_src_id, category_name, source_system, source_entity, source_id, insert_dt, update_dt)
SELECT -1, 'n. a.', 'n. a.', 'MANUAL', 'MANUAL', 'n. a.', DATE '1900-01-01', DATE '1900-01-01'
WHERE NOT EXISTS (SELECT 1 FROM bl_3nf.ce_product_categories WHERE category_id = -1);

INSERT INTO bl_3nf.ce_product_subcategories
    (subcategory_id, subcategory_src_id, subcategory_name, category_id, source_system, source_entity, source_id, insert_dt, update_dt)
SELECT -1, 'n. a.', 'n. a.', -1, 'MANUAL', 'MANUAL', 'n. a.', DATE '1900-01-01', DATE '1900-01-01'
WHERE NOT EXISTS (SELECT 1 FROM bl_3nf.ce_product_subcategories WHERE subcategory_id = -1);

INSERT INTO bl_3nf.ce_products
    (product_id, product_src_id, subcategory_id, prod_description, prod_color_variant,
     prod_unit_cost_ratio, prod_price_tier, source_system, source_entity, source_id, insert_dt, update_dt)
SELECT -1, 'n. a.', -1, 'n. a.', 'n. a.', -1, 'n. a.',
       'MANUAL', 'MANUAL', 'n. a.', DATE '1900-01-01', DATE '1900-01-01'
WHERE NOT EXISTS (SELECT 1 FROM bl_3nf.ce_products WHERE product_id = -1);

INSERT INTO bl_3nf.ce_stores
    (store_id, store_src_id, store_name, store_city, store_country, store_zip_code,
     store_latitude, store_longitude, store_num_employees, source_system, source_entity, source_id, insert_dt, update_dt)
SELECT -1, 'n. a.', 'n. a.', 'n. a.', 'n. a.', 'n. a.',
       -1, -1, -1, 'MANUAL', 'MANUAL', 'n. a.', DATE '1900-01-01', DATE '1900-01-01'
WHERE NOT EXISTS (SELECT 1 FROM bl_3nf.ce_stores WHERE store_id = -1);

INSERT INTO bl_3nf.ce_employees_scd
    (employee_id, employee_src_id, emp_store_id, emp_name, emp_position, emp_hire_date,
     emp_email, emp_employment_type, emp_department, source_system, source_entity, source_id,
     start_dt, end_dt, is_active, insert_dt)
SELECT -1, 'n. a.', -1, 'n. a.', 'n. a.', DATE '1900-01-01',
       'n. a.', 'n. a.', 'n. a.', 'MANUAL', 'MANUAL', 'n. a.',
       DATE '1990-01-01', DATE '9999-12-31', 'Y', DATE '1900-01-01'
WHERE NOT EXISTS (SELECT 1 FROM bl_3nf.ce_employees_scd WHERE employee_id = -1);

INSERT INTO bl_3nf.ce_dates
    (date_surr_id, date_src_id, day_num, day_name, day_of_week, month_num, month_name,
     quarter, year_num, is_weekend, source_system, source_entity, source_id, insert_dt)
SELECT DATE '1900-01-01', 'n. a.', -1, 'n. a.', -1, -1, 'n. a.',
       'n. a.', -1, FALSE, 'MANUAL', 'MANUAL', 'n. a.', DATE '1900-01-01'
WHERE NOT EXISTS (SELECT 1 FROM bl_3nf.ce_dates WHERE date_surr_id = DATE '1900-01-01');

COMMIT;