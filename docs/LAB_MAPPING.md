# Lab Skills → Where They Are Used in This Project

Every lab topic from the course (COM213, labs 3–17) is part of the working data warehouse. Each skill is used for a real purpose in the pipeline; none is copied in as a separate exercise.

| Lab | Topic | Where it is used in the project | Files |
|---|---|---|---|
| **3** | Basic `psql` commands | The whole warehouse is deployed with one psql script using `\set`, `\echo` and `\ir`; the structure is inspected with `\conninfo`, `\l`, `\dn`, `\dt` and `\d+` | `sql/deploy.sql`, `sql/reports/01_explore_structure.sql` |
| **4** | First SQL query | Business reports start with simple `SELECT ... FROM ... WHERE`, e.g. the loss-making transactions report | `sql/reports/02_business_questions.sql` (Q1) |
| **5** | Databases | Separate schemas per layer: `sa_us_sales`, `sa_intl_sales`, `bl_3nf`, `bl_dm`, `bl_cl`; database created with `createdb` | `sql/00_setup/`, `README.md` |
| **6** | Tables, data types, constraints | 25+ tables with chosen types (`DATE`, `TIMESTAMP`, `BIGINT`, `NUMERIC`, `VARCHAR`), `NOT NULL`, `DEFAULT` placeholders (`'n. a.'`, `-1`), `CHECK` constraints, sequences, identity columns | `sql/bl_3nf/ddl_bl_3nf.sql`, `sql/bl_dm/tables/ddl_bl_dm.sql`, `sql/bl_cl/tables/` |
| **7** | Primary keys | Surrogate PKs from sequences on every table; composite PK `(source_system, sale_src_id, event_dt)` on the partitioned fact table; `DATE` PK on `dim_dates` | `ddl_bl_3nf.sql`, `fct_sales_dd.sql`, `dim_dates.sql` |
| **8** | Foreign keys and relationships | FKs from `ce_sales` / `fct_sales_dd` to every dimension, product hierarchy category → subcategory → product; deliberately *logical-only* link to the SCD2 employee dimension | `ddl_bl_3nf.sql`, `fct_sales_dd.sql` |
| **9** | Database design basics | Two models of the same business: normalized **3NF** (history, no redundancy) and a denormalized **star schema** (fast reporting); grain declared as one invoice line | `docs/Introduction_to_DWH_and_ETL_Business_Template_task8.docx`, `docs/Source_to_Target_Data_Mapping.xlsx` |
| **10** | Viewing database and table structure | `information_schema` and `pg_catalog` queries list columns, constraints, partitions and table sizes; the ETL itself reads `pg_inherits` / `pg_class` to manage partitions | `sql/reports/01_explore_structure.sql`, `p_load_fct_sales_month.sql`, `p_load_fct_sales_window.sql` |
| **11** | Basic data operations | `INSERT` (every load), `UPDATE` (SCD1 overwrite, SCD2 closing old rows), `TRUNCATE` (staging and lookup refresh), `DELETE` (transactions demo), `INSERT ... ON CONFLICT` upserts, `MERGE INTO` (customers) | `sql/bl_cl/procedures/p_load_*.sql`, `sql/reports/03_transactions_acid.sql` |
| **12** | Querying data | Filtering, sorting, `LIMIT`, `CASE`, `COALESCE`, `NULLIF`, `IS DISTINCT FROM` for change detection | `sql/reports/02_business_questions.sql`, all `p_load_*` procedures |
| **13** | Aggregate functions | `COUNT`, `SUM`, `AVG`, `GROUP BY`, `HAVING`, `FILTER`; the materialized view `mv_sales_monthly`; all 8 data-quality tests are `COUNT ... HAVING COUNT(*) > 1` checks | `mv_sales_monthly.sql`, `mta_test_queries_seed_data.sql`, `02_business_questions.sql` (Q2, Q3) |
| **14** | Joining tables | `INNER` / `LEFT JOIN` across 5 dimensions to build each fact row; `LEFT JOIN LATERAL` picks the correct SCD2 employee version; joins on the full source triplet | `p_load_fct_sales_month.sql`, `p_load_ce_sales.sql`, `02_business_questions.sql` |
| **15** | Advanced querying | CTEs, subqueries, `EXISTS` / `NOT EXISTS`, `UNION ALL` (merging two sources), window functions (`ROW_NUMBER`, `RANK`, `LAG` for year-over-year), dynamic SQL with `EXECUTE format()`, cursors | `f_src_customers.sql`, `p_load_ce_stores.sql`, `p_run_all_tests.sql`, `02_business_questions.sql` (Q3–Q6) |
| **16** | Transactions and ACID | DDL wrapped in `BEGIN`/`COMMIT`; every procedure uses `EXCEPTION` → log → `RAISE` so a failed step rolls back; per-test savepoints in the test runner; ACID demo with `ROLLBACK` and `SAVEPOINT` | `ddl_bl_3nf.sql`, all `p_load_*`, `p_run_all_tests.sql`, `sql/reports/03_transactions_acid.sql` |
| **17** | Data import, export, backup | **Import:** 1.1M CSV rows read through `file_fdw` foreign tables. **Export:** `\copy` of the monthly summary and test results to CSV. **Backup:** `pg_dump` (full and schema-only) plus a verified `pg_restore` into a fresh database | `sql/sa_*/tables/ext_*.sql`, `sql/reports/04_import_export.sql`, `scripts/backup_restore.sh` |

## Beyond the labs

- **SCD1 / SCD2** dimension history: `p_load_ce_customers.sql`, `p_load_ce_employees_scd.sql`
- **Range partitioning** with a rolling 3-month window: `fct_sales_dd.sql`, `p_load_fct_sales_window.sql`
- **Indexes**, including partial unique indexes: `ix_fct_sales_dd.sql`, `ddl_bl_3nf.sql`
- **Stored procedures and functions** (PL/pgSQL), composite types, logging: `sql/bl_cl/`
- **Roles and privileges:** `sql/bl_cl/roles/grants.sql`
- **SQL injection** attack and defence: `security/sql_injection/`
