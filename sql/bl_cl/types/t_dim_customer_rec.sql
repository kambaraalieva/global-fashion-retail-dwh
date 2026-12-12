-- Composite type for the customer row

DROP TYPE IF EXISTS bl_cl.t_dim_customer_rec CASCADE;


CREATE TYPE bl_cl.t_dim_customer_rec AS (
    customer_src_id    VARCHAR(50),
    cust_name          VARCHAR(255),
    cust_city          VARCHAR(100),
    cust_country       VARCHAR(100),
    cust_email         VARCHAR(255),
    cust_phone         VARCHAR(50),
    cust_gender        VARCHAR(20),
    cust_date_of_birth DATE,
    cust_job_title     VARCHAR(255),
    source_system      VARCHAR(100),
    source_entity      VARCHAR(100)
);

-- DIM_CUSTOMERS (SCD1): cursor + composite type + upsert;
