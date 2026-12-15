# Global Fashion Retail: PostgreSQL Data Warehouse and ETL

A complete data warehouse for a multinational fashion retailer. It merges two independent sales systems into one conformed 3NF model, then publishes a partitioned star schema for reporting.

| Source | Channel | Rows | Attributes |
|---|---|---|---|
| **Source 1: United States** | In-store, 5 stores | ~289K lines | Rich: full customer profile, employee position and department |
| **Source 2: International** | China, Germany, UK, France, Spain, Portugal, 30 stores | ~811K lines | Lean: customer name, city and country; employee name only |

**Fact grain:** one row = one product line item within one invoice (2023-01-01 to 2025-03-18).

## Architecture

```mermaid
flowchart LR
    subgraph SRC["Source systems"]
        US["US in-store<br/>CSV · ~289K lines"]
        INTL["International online<br/>CSV · ~811K lines"]
    end
    subgraph SA["SA · staging"]
        EXT["ext_* foreign tables<br/>(file_fdw)"]
        SRCT["src_* tables<br/>deduplicated"]
    end
    subgraph N3["BL_3NF · normalized history"]
        CE["8 CE_ tables<br/>both sources merged"]
    end
    subgraph DM["BL_DM · star schema"]
        DIM["5 DIM_ tables"]
        FCT["fct_sales_dd<br/>monthly partitions"]
        MV["mv_sales_monthly"]
    end
    BI(["Reports / BI"])
    US --> EXT
    INTL --> EXT
    EXT --> SRCT --> CE --> DIM
    CE --> FCT
    DIM --> FCT --> MV --> BI
```

All loading logic lives in the **BL_CL** schema (procedures, functions, lookups, logging, tests). It moves data between layers but stores none of the business data itself.

| Layer | Schema | Contents |
|---|---|---|
| Staging | `sa_us_sales`, `sa_intl_sales` | `ext_*` foreign tables over the CSVs, `src_*` deduplicated copies |
| 3NF | `bl_3nf` | `ce_customers`, `ce_product_categories`, `ce_product_subcategories`, `ce_products`, `ce_stores`, `ce_employees_scd` (SCD2), `ce_dates`, `ce_sales` |
| Dimensional | `bl_dm` | `dim_customers`, `dim_products`, `dim_stores`, `dim_employees_scd` (SCD2), `dim_dates`, `fct_sales_dd` (partitioned monthly), `mv_sales_monthly` |
| Code | `bl_cl` | Lookups, procedures, functions, process log, data quality tests |

## Data model

The same business is modeled twice, for two different jobs.

### BL_3NF: normalized, full history

The product hierarchy is split into three tables (category → subcategory → product), so no value is stored twice. Customers, stores and employees keep their source system, so IDs from the two sources never collide.

```mermaid
erDiagram
    ce_product_categories ||--o{ ce_product_subcategories : contains
    ce_product_subcategories ||--o{ ce_products : contains
    ce_products ||--o{ ce_sales : "sold in"
    ce_customers ||--o{ ce_sales : buys
    ce_stores ||--o{ ce_sales : "sold at"
    ce_dates ||--o{ ce_sales : "sold on"
    ce_stores ||--o{ ce_employees_scd : employs
    ce_employees_scd ||..o{ ce_sales : "served (logical link)"

    ce_sales {
        bigint sale_id PK
        varchar sale_src_id
        int customer_id FK
        int product_id FK
        int store_id FK
        int employee_id "logical FK"
        date date_surr_id FK
        numeric gross_sales_amount
        numeric net_sales_amount
        numeric cost_amount
        numeric margin_amount
        numeric discount
    }
    ce_customers {
        int customer_id PK
        varchar customer_src_id
        varchar cust_name
        varchar cust_city
        varchar cust_country
        varchar cust_email "US only"
        date cust_date_of_birth "US only"
    }
    ce_products {
        int product_id PK
        varchar product_src_id
        int subcategory_id FK
        varchar prod_description
        varchar prod_price_tier
        numeric prod_unit_cost_ratio
    }
    ce_product_subcategories {
        int subcategory_id PK
        varchar subcategory_name
        int category_id FK
    }
    ce_product_categories {
        int category_id PK
        varchar category_name
    }
    ce_stores {
        int store_id PK
        varchar store_name
        varchar store_city
        varchar store_country
        int store_num_employees
    }
    ce_employees_scd {
        int employee_id PK
        varchar employee_src_id
        int emp_store_id FK
        varchar emp_position
        varchar emp_department
        timestamp start_dt "SCD2"
        timestamp end_dt "SCD2"
        char is_active "SCD2"
    }
    ce_dates {
        date date_surr_id PK
        varchar day_name
        smallint month_num
        varchar quarter
        smallint year_num
        boolean is_weekend
    }
```

### BL_DM: star schema for reporting

One fact table surrounded by five dimensions. The product hierarchy is **flattened** into `dim_products`, so a report needs one join instead of three. The employee link is logical only (no FK constraint), because `dim_employees_scd` keeps several versions of each employee.

```mermaid
erDiagram
    dim_customers ||--o{ fct_sales_dd : customer
    dim_products ||--o{ fct_sales_dd : product
    dim_stores ||--o{ fct_sales_dd : store
    dim_dates ||--o{ fct_sales_dd : date
    dim_employees_scd ||..o{ fct_sales_dd : "employee (logical link)"

    fct_sales_dd {
        date event_dt PK "partition key"
        varchar source_system PK
        varchar sale_src_id PK
        bigint customer_surr_id FK
        bigint product_surr_id FK
        bigint store_surr_id FK
        bigint employee_surr_id "logical FK"
        float fct_gross_sales_amt
        float fct_net_sales_amt
        float fct_cost_amt
        float fct_margin_amt
        float fct_discount_amt
        float fct_margin_pct
    }
    dim_customers {
        bigint customer_surr_id PK
        varchar cust_name
        varchar cust_city
        varchar cust_country
        varchar cust_gender
        date cust_date_of_birth
    }
    dim_products {
        bigint product_surr_id PK
        varchar prod_description
        varchar prod_price_tier
        varchar prod_subcategory_name "flattened"
        varchar prod_category_name "flattened"
    }
    dim_stores {
        bigint store_surr_id PK
        varchar store_name
        varchar store_city
        varchar store_country
        int store_num_employees
    }
    dim_employees_scd {
        bigint employee_surr_id PK
        varchar emp_name
        varchar emp_position
        timestamp start_dt "SCD2"
        timestamp end_dt "SCD2"
        varchar is_active "SCD2"
    }
    dim_dates {
        date date_surr_id PK
        varchar day_name
        int month
        int quarter
        int year
        varchar is_weekend
    }
```

### Star vs snowflake

A **snowflake** schema normalizes the dimensions themselves: the product hierarchy would be split into three dimension tables, as below. This alternative was **not built**; it is shown for comparison.

```mermaid
erDiagram
    dim_customers ||--o{ fct_sales_dd : customer
    dim_products ||--o{ fct_sales_dd : product
    dim_stores ||--o{ fct_sales_dd : store
    dim_dates ||--o{ fct_sales_dd : date
    dim_employees_scd ||..o{ fct_sales_dd : "employee (logical link)"
    dim_product_subcategories ||--o{ dim_products : "belongs to"
    dim_product_categories ||--o{ dim_product_subcategories : "belongs to"

    fct_sales_dd {
        date event_dt PK
        bigint customer_surr_id FK
        bigint product_surr_id FK
        bigint store_surr_id FK
        bigint employee_surr_id "logical FK"
        float fct_net_sales_amt
        float fct_margin_amt
    }
    dim_products {
        bigint product_surr_id PK
        varchar prod_description
        varchar prod_price_tier
        bigint subcategory_surr_id FK
    }
    dim_product_subcategories {
        bigint subcategory_surr_id PK
        varchar subcategory_name
        bigint category_surr_id FK
    }
    dim_product_categories {
        bigint category_surr_id PK
        varchar category_name
    }
    dim_customers {
        bigint customer_surr_id PK
        varchar cust_name
    }
    dim_stores {
        bigint store_surr_id PK
        varchar store_name
    }
    dim_employees_scd {
        bigint employee_surr_id PK
        varchar emp_name
    }
    dim_dates {
        date date_surr_id PK
        int year
    }
```

| | Star (built) | Snowflake (alternative) |
|---|---|---|
| Product hierarchy | Flattened into `dim_products` | `dim_products` → `dim_product_subcategories` → `dim_product_categories` |
| Joins for a sales-by-category report | 1 (fact → `dim_products`) | 3 (fact → products → subcategories → categories) |
| Repeated values | Category names repeat on each product row | Each name stored once |
| Suited to | Fast, simple BI queries | Saving space, very large or frequently changing hierarchies |

The star schema was chosen because reports are read far more often than the hierarchy changes, and the normalized form already exists in BL_3NF. In effect, **BL_3NF plays the normalized role and BL_DM the denormalized one.**

## ETL pipeline

One call runs the whole pipeline in dependency order. Every step writes to the process log, and any failure is logged and rolled back.

```mermaid
flowchart LR
    ALL(["CALL p_load_all()"]) --> S1["1 · Staging<br/>src_* rebuilt"]
    S1 --> S2["2 · Defaults<br/>-1 rows"]
    S2 --> S3["3 · BL_3NF<br/>SCD1 + SCD2"]
    S3 --> S4["4 · BL_DM<br/>dimensions"]
    S4 --> S5["5 · Facts<br/>partitions + MV"]
    S5 --> S6["6 · Tests<br/>8 checks"]
    S6 --> LOG[("mta_process_log<br/>every step logged")]
```

### Key techniques

- **SCD1** (customers, products, stores): `MERGE` / `INSERT ... ON CONFLICT` with an `IS DISTINCT FROM` guard, so reruns touch 0 rows.
- **SCD2** (employees): the old version is closed and a new one opened, using one shared `clock_timestamp()` so ranges never go backwards.
- **Partitioning**: `fct_sales_dd` is `PARTITION BY RANGE (event_dt)` with one partition per month. A rolling window is kept live; old months are dropped with `DETACH` + `DROP`.
  ```mermaid
  flowchart LR
      OLD["fct_sales_dd_2024_12<br/>DETACH + DROP"]:::old
      P1["fct_sales_dd_2025_01"]:::live
      P2["fct_sales_dd_2025_02"]:::live
      P3["fct_sales_dd_2025_03"]:::live
      NEXT["next month<br/>CREATE → LOAD → ATTACH"]:::new
      OLD -.- P1 --- P2 --- P3 -.- NEXT
      classDef old fill:#eee,stroke:#999,color:#888,stroke-dasharray:4
      classDef live fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
      classDef new fill:#dcfce7,stroke:#16a34a,color:#14532d
  ```
- **Restartability**: `p_load_all()` can be called any number of times without creating duplicates.
- **Logging**: every procedure writes to `bl_cl.mta_process_log`.
- **Data quality**: 8 tests stored as data in `bl_cl.mta_test_queries` and executed by a cursor-driven runner, `p_run_all_tests()`.
- **Security**: see [`security/sql_injection`](security/sql_injection/).

## Repository layout

```
sql/
  deploy.sql            ← builds everything in the correct order
  00_setup/             extensions, file server, schemas, SCD2 timestamp fix
  sa_us_sales/          staging for Source 1
  sa_intl_sales/        staging for Source 2
  bl_3nf/               3NF DDL
  bl_dm/                star schema DDL, partitioned fact, materialized view
  bl_cl/                functions, procedures, logging and test tables, grants
  reports/              structure, business questions, transactions/ACID, import/export
data/sample/            1,000-row samples of each source (full data is not in git)
security/sql_injection/ SQL injection demo and defences
scripts/                95/5 split script, backup_restore.sh (pg_dump / pg_restore)
docs/                   business template, deck, source-to-target mapping, LAB_MAPPING.md
```

## How to run

**Requirements:** PostgreSQL 16+ (developed on 18) with the `file_fdw` extension.

1. **Put the source CSVs where the staging tables expect them:**
   ```
   /Library/PostgreSQL/18/dwh_data/dataset_source1_US.csv
   /Library/PostgreSQL/18/dwh_data/dataset_source2_INTL.csv
   ```
   To try it without the full data, copy the files from `data/sample/` there under those names. For a different folder, edit `filename` in `sql/sa_*/tables/ext_*.sql`.

2. **Create an empty database and deploy:**
   ```bash
   createdb gfr_dwh
   cd sql
   psql -d gfr_dwh -v ON_ERROR_STOP=1 -f deploy.sql
   ```
   ⚠️ `deploy.sql` drops and recreates the `sa_*`, `bl_3nf` and `bl_cl` schemas. Use an empty database.

3. **Run the full pipeline:** staging → 3NF → DM → facts → tests.
   ```sql
   CALL bl_cl.p_load_all();                        -- default window: Jan–Mar 2025
   CALL bl_cl.p_load_all(DATE '2023-01-01', 1);    -- e.g. for the sample data
   ```

4. **Check the results:**
   ```sql
   SELECT test_name, actual_value, passed FROM bl_cl.mta_test_results;
   SELECT * FROM bl_cl.mta_process_log ORDER BY log_id DESC LIMIT 20;
   SELECT * FROM bl_dm.mv_sales_monthly ORDER BY sales_month;
   ```

5. **Business reports and course demos:**
   ```bash
   psql -d gfr_dwh -f sql/reports/02_business_questions.sql
   ./scripts/backup_restore.sh gfr_dwh
   ```
   See [`docs/LAB_MAPPING.md`](docs/LAB_MAPPING.md) for how each course lab is used in the project.

## Web interface

A Streamlit app in `app/` gives a browser interface to the warehouse (Russian / English):

| Page | Shows |
|---|---|
| Overview | Row counts per layer, data quality tests, process log |
| Run ETL | Runs `CALL bl_cl.p_load_all()`, timing, before/after row counts |
| History & partitions | SCD2 employee versions, monthly partitions of the fact table |
| Reports | Monthly sales trend, sales by market and price tier, loss-making subcategories, sales per employee |
| SQL injection | The same input through a vulnerable query (string concatenation) and a parameterized one, side by side |

```bash
pip install -r app/requirements.txt
streamlit run app/app.py          # opens http://localhost:8501
```

Enter the database name and password in the sidebar. Every query on the vulnerable side runs inside a transaction that is always rolled back, so the injection demo cannot change real data.

## Verified

Deployed from scratch on PostgreSQL 16 with the sample data: all objects created without errors, `p_load_all()` completed, all 8 data quality tests passed, and a second run produced identical row counts (restartable).
