# SQL Injection: Attack and Defence

This folder demonstrates SQL injection against the Global Fashion Retail DWH and shows how to defend against it.

| File | What it shows |
|---|---|
| `01_sql_injection_demo.sql` | Database side: a vulnerable PL/pgSQL report, 5 attacks, 3 fixes, and a least-privilege role |
| `02_app_injection_demo.py` | Application side: a console customer report with an unsafe and a safe search |

## How to run

```bash
# Requires the DWH to be deployed and loaded first (see the main README)
psql -d gfr_dwh -f 01_sql_injection_demo.sql

pip install psycopg2-binary
PGDATABASE=gfr_dwh PGUSER=postgres PGPASSWORD=... python 02_app_injection_demo.py
```

Run the CLEAN-UP block at the end of the SQL file afterwards. It removes the deliberately vulnerable objects.

## What SQL injection is

User input gets pasted into the SQL text, so the database runs the input as **code** instead of treating it as a **value**. A quote `'` closes the string early, and whatever follows becomes part of the query.

## Attacks demonstrated

| # | Input | Effect |
|---|---|---|
| 1 | `' OR '1'='1` | Always-true condition, so every customer is returned |
| 2 | `x' UNION ALL SELECT cust_name, cust_email, cust_phone FROM bl_dm.dim_customers --` | Steals customer e-mails and phone numbers (PII) |
| 3 | `x' UNION ALL SELECT emp_name, emp_email, emp_position FROM bl_dm.dim_employees_scd --` | Reads a table the report never touches |
| 4 | `x' UNION ALL SELECT current_user, version(), current_database() --` | Reconnaissance: user, server version, table list |
| 5 | `x'; DELETE FROM bl_cl.demo_victim; --` | Stacked query that destroys data |

## How the DWH code is already protected

The ETL in `sql/bl_cl/` uses dynamic SQL in several places, and it is written safely:

- **`p_load_fct_sales_month`** builds partition names with `quote_ident()` and passes dates with `format('%L')`. Values are never pasted into the SQL as raw text.
- **`p_load_fct_sales_window`** drops old partitions with `format('... %I', v_part)`, so identifiers are always quoted.
- **Static SQL in PL/pgSQL** (all `p_load_ce_*` and `p_load_dim_*` procedures): variables in ordinary queries are bound as parameters automatically.
- **`p_run_all_tests`** executes SQL stored in `bl_cl.mta_test_queries`. That is safe only because nobody except the ETL owner can write to that table. The SQL itself is trusted code, so write access to the table must stay restricted.

## Defence checklist

1. Prefer static SQL. Use dynamic SQL only when the structure itself must change.
2. Bind values with `EXECUTE ... USING $1` or `format('%L')`. Never use `||`.
3. Quote identifiers with `format('%I')` or `quote_ident()`, and validate them against a whitelist.
4. Use parameterized queries in applications (`cur.execute(sql, (value,))`), never f-strings.
5. Apply least privilege: reporting users get `EXECUTE` on safe functions only, with no direct table access and no PII columns.
6. Use `SECURITY DEFINER` functions with a fixed `search_path`.
7. Validate input types and lengths, hide raw database errors from users, and log suspicious input.
