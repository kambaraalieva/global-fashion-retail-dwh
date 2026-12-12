# Global Fashion Retail: PostgreSQL Data Warehouse and ETL

A complete data warehouse for a multinational fashion retailer. It merges two independent sales systems into one conformed 3NF model, then publishes a partitioned star schema for reporting.

| Source | Channel | Rows | Attributes |
|---|---|---|---|
| **Source 1: United States** | In-store, 5 stores | ~289K lines | Rich: full customer profile, employee position and department |
| **Source 2: International** | China, Germany, UK, France, Spain, Portugal, 30 stores | ~811K lines | Lean: customer name, city and country; employee name only |

**Fact grain:** one row = one product line item within one invoice (2023-01-01 to 2025-03-18).

## Architecture

```
 CSV files ──file_fdw──▶ SA (staging) ──▶ BL_3NF (normalized history) ──▶ BL_DM (star schema)
                          EXT + SRC        8 CE_ tables                     5 DIM_ + partitioned FCT_
                                     ▲                          ▲
                                     └──────── BL_CL ───────────┘
                        all load procedures, functions, lookups, logging, tests
```

| Layer | Schema | Contents |
|---|---|---|
| Staging | `sa_us_sales`, `sa_intl_sales` | `ext_*` foreign tables over the CSVs, `src_*` deduplicated copies |
| 3NF | `bl_3nf` | `ce_customers`, `ce_product_categories`, `ce_product_subcategories`, `ce_products`, `ce_stores`, `ce_employees_scd` (SCD2), `ce_dates`, `ce_sales` |
| Dimensional | `bl_dm` | `dim_customers`, `dim_products`, `dim_stores`, `dim_employees_scd` (SCD2), `dim_dates`, `fct_sales_dd` (partitioned monthly), `mv_sales_monthly` |
| Code | `bl_cl` | Lookups, procedures, functions, process log, data quality tests |

### Key techniques

- **SCD1** (customers, products, stores): `MERGE` / `INSERT ... ON CONFLICT` with an `IS DISTINCT FROM` guard, so reruns touch 0 rows.
- **SCD2** (employees): the old version is closed and a new one opened, using one shared `clock_timestamp()` so ranges never go backwards.
- **Partitioning**: `fct_sales_dd` is `PARTITION BY RANGE (event_dt)` with one partition per month. A rolling window is kept live; old months are dropped with `DETACH` + `DROP`.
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

## Verified

Deployed from scratch on PostgreSQL 16 with the sample data: all objects created without errors, `p_load_all()` completed, all 8 data quality tests passed, and a second run produced identical row counts (restartable).
