"""
Global Fashion Retail DWH - web interface.

Run:
    pip install -r app/requirements.txt
    streamlit run app/app.py
Then open http://localhost:8501

Connection settings come from the sidebar, prefilled from the environment
variables PGHOST, PGPORT, PGDATABASE, PGUSER and PGPASSWORD.
"""
import os
import time
from contextlib import closing

import pandas as pd
import psycopg2
import streamlit as st

st.set_page_config(page_title="Global Fashion Retail DWH", page_icon="🗄️", layout="wide")

# ---------------------------------------------------------------------
# Texts (Russian / English)
# ---------------------------------------------------------------------
T = {
    "ru": {
        "conn": "Подключение", "host": "Хост", "port": "Порт", "db": "База данных", "user": "Пользователь",
        "pwd": "Пароль", "connect": "Подключиться", "connected": "Подключено", "not_connected": "Нет подключения",
        "nav": "Раздел", "p_over": "Обзор", "p_run": "Запуск ETL", "p_hist": "История и партиции",
        "p_rep": "Отчёты", "p_sql": "SQL-инъекция",
        "over_title": "Хранилище данных: обзор", "layers": "Строки по слоям", "tests": "Тесты качества данных",
        "log": "Журнал процессов (последние 15 шагов)", "passed": "пройдено",
        "run_title": "Запуск всего ETL-процесса", "run_text": "Один вызов: staging → 3NF → витрина → партиции → сводка → 8 тестов.",
        "run_btn": "Запустить CALL bl_cl.p_load_all()", "running": "Выполняется…", "done_in": "Готово за",
        "sec": "с", "before": "До", "after": "После", "change": "Изменение", "same": "Количество строк не изменилось: повторный запуск ничего не дублирует.",
        "hist_title": "История сотрудников (SCD2) и партиции", "scd2": "Сотрудники с несколькими версиями",
        "parts": "Месячные партиции fct_sales_dd", "no_rows": "Нет строк.",
        "rep_title": "Бизнес-отчёты", "rep_pick": "Отчёт",
        "r_trend": "Продажи по месяцам (вся история, 3NF)", "r_tier": "Выручка по рынкам и ценовым сегментам",
        "r_loss": "Убыточные подкатегории по странам", "r_staff": "Нагрузка на сотрудника по магазинам",
        "sql_title": "SQL-инъекция: атака и защита",
        "sql_text": "Отчёт «клиенты по стране». Слева запрос собирается склейкой строк, справа значение передаётся параметром.",
        "input": "Страна (ввод пользователя)", "presets": "Готовые варианты ввода",
        "unsafe": "Уязвимо: склейка строк (f-string)", "safe": "Безопасно: параметризованный запрос",
        "sent": "SQL, отправленный в базу", "param": "параметр", "rows": "строк",
        "rolled": "Защитная мера демо: каждый уязвимый запрос откатывается (ROLLBACK), поэтому реальные данные не меняются.",
        "victim": "Строк в bl_cl.demo_victim во время запроса", "victim_was": "было",
        "etl_safe": "Как защищён настоящий ETL-код", "etl_safe_text": "Процедуры партиций используют quote_ident() / format('%I') и format('%L'):",
        "err": "Ошибка базы данных",
        "presets_list": ["Germany", "' OR '1'='1", "x' UNION ALL SELECT cust_name, cust_email, cust_phone FROM bl_dm.dim_customers --",
                         "x' UNION ALL SELECT emp_name, emp_email, emp_position FROM bl_dm.dim_employees_scd --",
                         "x' UNION ALL SELECT current_user::text, version(), current_database()::text --",
                         "x'; DELETE FROM bl_cl.demo_victim; --"],
        "preset_names": ["Обычный ввод", "Все строки", "Утечка email и телефонов", "Данные сотрудников",
                         "Разведка: пользователь и версия", "Удаление данных"],
    },
    "en": {
        "conn": "Connection", "host": "Host", "port": "Port", "db": "Database", "user": "User",
        "pwd": "Password", "connect": "Connect", "connected": "Connected", "not_connected": "Not connected",
        "nav": "Section", "p_over": "Overview", "p_run": "Run ETL", "p_hist": "History & partitions",
        "p_rep": "Reports", "p_sql": "SQL injection",
        "over_title": "Data warehouse overview", "layers": "Rows per layer", "tests": "Data quality tests",
        "log": "Process log (latest 15 steps)", "passed": "passed",
        "run_title": "Run the whole ETL pipeline", "run_text": "One call: staging → 3NF → data mart → partitions → summary → 8 tests.",
        "run_btn": "Run CALL bl_cl.p_load_all()", "running": "Running…", "done_in": "Finished in",
        "sec": "s", "before": "Before", "after": "After", "change": "Change", "same": "Row counts unchanged: a second run duplicates nothing.",
        "hist_title": "Employee history (SCD2) and partitions", "scd2": "Employees with more than one version",
        "parts": "Monthly partitions of fct_sales_dd", "no_rows": "No rows.",
        "rep_title": "Business reports", "rep_pick": "Report",
        "r_trend": "Sales by month (full history, 3NF)", "r_tier": "Net sales by market and price tier",
        "r_loss": "Loss-making subcategories by country", "r_staff": "Sales per employee by store",
        "sql_title": "SQL injection: attack and defence",
        "sql_text": "A “customers by country” report. Left: the query is built by gluing strings. Right: the value is sent as a parameter.",
        "input": "Country (user input)", "presets": "Preset inputs",
        "unsafe": "Vulnerable: string concatenation (f-string)", "safe": "Safe: parameterized query",
        "sent": "SQL sent to the database", "param": "parameter", "rows": "rows",
        "rolled": "Demo safety net: every vulnerable query is rolled back (ROLLBACK), so real data never changes.",
        "victim": "Rows in bl_cl.demo_victim during the query", "victim_was": "was",
        "etl_safe": "How the real ETL code is protected", "etl_safe_text": "Partition procedures use quote_ident() / format('%I') and format('%L'):",
        "err": "Database error",
        "presets_list": ["Germany", "' OR '1'='1", "x' UNION ALL SELECT cust_name, cust_email, cust_phone FROM bl_dm.dim_customers --",
                         "x' UNION ALL SELECT emp_name, emp_email, emp_position FROM bl_dm.dim_employees_scd --",
                         "x' UNION ALL SELECT current_user::text, version(), current_database()::text --",
                         "x'; DELETE FROM bl_cl.demo_victim; --"],
        "preset_names": ["Normal input", "All rows", "Leak e-mails and phones", "Employee data",
                         "Recon: user and version", "Delete data"],
    },
}

lang = st.sidebar.radio("Язык / Language", ["ru", "en"], horizontal=True,
                        format_func=lambda x: "Русский" if x == "ru" else "English")
L = T[lang]

# ---------------------------------------------------------------------
# Connection
# ---------------------------------------------------------------------
st.sidebar.header(L["conn"])
with st.sidebar.form("conn_form"):
    host = st.text_input(L["host"], os.getenv("PGHOST", "localhost"))
    port = st.text_input(L["port"], os.getenv("PGPORT", "5432"))
    dbname = st.text_input(L["db"], os.getenv("PGDATABASE", "postgres"))
    user = st.text_input(L["user"], os.getenv("PGUSER", "postgres"))
    password = st.text_input(L["pwd"], os.getenv("PGPASSWORD", ""), type="password")
    if st.form_submit_button(L["connect"]):
        st.session_state["db"] = dict(host=host, port=port, dbname=dbname, user=user, password=password)


def connect(autocommit=True):
    conn = psycopg2.connect(**st.session_state["db"], connect_timeout=5)
    conn.autocommit = autocommit
    return conn


def query(sql, params=None):
    with closing(connect()) as conn, conn.cursor() as cur:
        cur.execute(sql, params)
        cols = [d[0] for d in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)


if "db" not in st.session_state and os.getenv("PGDATABASE"):
    st.session_state["db"] = dict(host=host, port=port, dbname=dbname, user=user, password=password)

if "db" not in st.session_state:
    st.sidebar.warning(L["not_connected"])
    st.title("Global Fashion Retail DWH")
    st.info("← " + L["conn"])
    st.stop()

try:
    query("SELECT 1")
    st.sidebar.success(f"{L['connected']}: {st.session_state['db']['dbname']}")
except psycopg2.Error as e:
    st.sidebar.error(f"{L['err']}: {e}")
    st.stop()

page = st.sidebar.radio(L["nav"], ["over", "run", "hist", "rep", "sql"],
                        format_func=lambda p: L["p_" + p], key="page")

# ---------------------------------------------------------------------
# Shared queries
# ---------------------------------------------------------------------
COUNTS_SQL = """
SELECT 'sa_us_sales.src_us_sales' AS table_name, COUNT(*) AS row_count FROM sa_us_sales.src_us_sales
UNION ALL SELECT 'sa_intl_sales.src_intl_sales', COUNT(*) FROM sa_intl_sales.src_intl_sales
UNION ALL SELECT 'bl_3nf.ce_sales',              COUNT(*) FROM bl_3nf.ce_sales
UNION ALL SELECT 'bl_3nf.ce_customers',          COUNT(*) FROM bl_3nf.ce_customers
UNION ALL SELECT 'bl_3nf.ce_products',           COUNT(*) FROM bl_3nf.ce_products
UNION ALL SELECT 'bl_3nf.ce_employees_scd',      COUNT(*) FROM bl_3nf.ce_employees_scd
UNION ALL SELECT 'bl_dm.dim_customers',          COUNT(*) FROM bl_dm.dim_customers
UNION ALL SELECT 'bl_dm.dim_products',           COUNT(*) FROM bl_dm.dim_products
UNION ALL SELECT 'bl_dm.fct_sales_dd',           COUNT(*) FROM bl_dm.fct_sales_dd
"""
TESTS_SQL = """
SELECT test_name, actual_value, expected_value,
       CASE WHEN passed THEN 'PASS' ELSE 'FAIL' END AS result, run_datetime
FROM bl_cl.mta_test_results ORDER BY result_id
"""
LOG_SQL = """
SELECT log_datetime, procedure_name, target_table, rows_affected, log_status
FROM bl_cl.mta_process_log ORDER BY log_id DESC LIMIT 15
"""


def show_tests():
    tests = query(TESTS_SQL)
    if tests.empty:
        st.write(L["no_rows"])
        return
    ok = (tests["result"] == "PASS").sum()
    st.metric(L["tests"], f"{ok} / {len(tests)} {L['passed']}")
    st.dataframe(tests, hide_index=True, use_container_width=True)


# ---------------------------------------------------------------------
# Page: overview
# ---------------------------------------------------------------------
if page == "over":
    st.title(L["over_title"])
    counts = query(COUNTS_SQL)
    c = dict(zip(counts.table_name, counts.row_count))
    m1, m2, m3, m4 = st.columns(4)
    m1.metric("SA · src rows", f"{c['sa_us_sales.src_us_sales'] + c['sa_intl_sales.src_intl_sales']:,}".replace(",", " "))
    m2.metric("3NF · ce_sales", f"{c['bl_3nf.ce_sales']:,}".replace(",", " "))
    m3.metric("DM · fct_sales_dd", f"{c['bl_dm.fct_sales_dd']:,}".replace(",", " "))
    m4.metric("DM · dim_customers", f"{c['bl_dm.dim_customers']:,}".replace(",", " "))
    st.subheader(L["layers"])
    st.dataframe(counts, hide_index=True, use_container_width=True)
    st.subheader(L["tests"])
    show_tests()
    st.subheader(L["log"])
    st.dataframe(query(LOG_SQL), hide_index=True, use_container_width=True)

# ---------------------------------------------------------------------
# Page: run the pipeline
# ---------------------------------------------------------------------
elif page == "run":
    st.title(L["run_title"])
    st.write(L["run_text"])
    st.code("CALL bl_cl.p_load_all();", language="sql")
    if st.button(L["run_btn"], type="primary"):
        before = query(COUNTS_SQL)
        with st.spinner(L["running"]):
            t0 = time.time()
            try:
                with closing(connect()) as conn, conn.cursor() as cur:
                    cur.execute("CALL bl_cl.p_load_all();")
            except psycopg2.Error as e:
                st.error(f"{L['err']}: {e.pgerror or e}")
                st.stop()
            seconds = time.time() - t0
        after = query(COUNTS_SQL)
        st.success(f"{L['done_in']} {seconds:.1f} {L['sec']}")
        cmp = before.rename(columns={"row_count": L["before"]})
        cmp[L["after"]] = after["row_count"]
        cmp[L["change"]] = cmp[L["after"]] - cmp[L["before"]]
        st.dataframe(cmp, hide_index=True, use_container_width=True)
        if (cmp[L["change"]] == 0).all():
            st.info(L["same"])
        show_tests()
        st.subheader(L["log"])
        st.dataframe(query(LOG_SQL), hide_index=True, use_container_width=True)

# ---------------------------------------------------------------------
# Page: SCD2 history and partitions
# ---------------------------------------------------------------------
elif page == "hist":
    st.title(L["hist_title"])
    st.subheader(L["scd2"])
    scd2 = query("""
        SELECT employee_src_id, emp_name, emp_position, emp_department, start_dt, end_dt, is_active
        FROM bl_3nf.ce_employees_scd
        WHERE (source_system, employee_src_id) IN (
              SELECT source_system, employee_src_id FROM bl_3nf.ce_employees_scd
              GROUP BY source_system, employee_src_id HAVING COUNT(*) > 1 LIMIT 5)
        ORDER BY employee_src_id, start_dt""")
    if scd2.empty:
        st.write(L["no_rows"])
    else:
        st.dataframe(scd2, hide_index=True, use_container_width=True)
    st.subheader(L["parts"])
    parts = query("""
        SELECT c.relname AS partition_name,
               pg_get_expr(c.relpartbound, c.oid) AS date_range,
               (SELECT COUNT(*) FROM bl_dm.fct_sales_dd f WHERE f.tableoid = c.oid) AS row_count
        FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid
        WHERE i.inhparent = 'bl_dm.fct_sales_dd'::regclass
        ORDER BY c.relname""")
    if parts.empty:
        st.write(L["no_rows"])
    else:
        st.bar_chart(parts, x="partition_name", y="row_count")
        st.dataframe(parts, hide_index=True, use_container_width=True)

# ---------------------------------------------------------------------
# Page: business reports
# ---------------------------------------------------------------------
elif page == "rep":
    st.title(L["rep_title"])
    report = st.selectbox(L["rep_pick"], ["trend", "tier", "loss", "staff"], format_func=lambda r: L["r_" + r])
    if report == "trend":
        df = query("""
            SELECT date_trunc('month', date_surr_id)::date AS sales_month,
                   ROUND(SUM(net_sales_amount)::numeric, 0)::float AS net_sales
            FROM bl_3nf.ce_sales GROUP BY 1 ORDER BY 1""")
        if not df.empty:
            st.line_chart(df, x="sales_month", y="net_sales")
    elif report == "tier":
        df = query("""
            SELECT s.store_country, p.prod_price_tier,
                   ROUND(SUM(f.fct_net_sales_amt)::numeric, 0)::float AS net_sales,
                   ROUND(AVG(f.fct_margin_pct)::numeric, 1)::float     AS avg_margin_pct
            FROM bl_dm.fct_sales_dd f
            JOIN bl_dm.dim_products p ON p.product_surr_id = f.product_surr_id
            JOIN bl_dm.dim_stores   s ON s.store_surr_id   = f.store_surr_id
            WHERE p.prod_price_tier <> 'n.a.'
            GROUP BY 1, 2 ORDER BY 1, 2""")
        if not df.empty:
            st.bar_chart(df, x="store_country", y="net_sales", color="prod_price_tier", stack=False)
    elif report == "loss":
        df = query("""
            SELECT s.store_country, p.prod_category_name, p.prod_subcategory_name,
                   COUNT(*) AS lines,
                   ROUND(SUM(f.fct_margin_amt)::numeric, 2)::float AS margin
            FROM bl_dm.fct_sales_dd f
            JOIN bl_dm.dim_products p ON p.product_surr_id = f.product_surr_id
            JOIN bl_dm.dim_stores   s ON s.store_surr_id   = f.store_surr_id
            GROUP BY 1, 2, 3 HAVING SUM(f.fct_margin_amt) < 0 ORDER BY margin""")
    else:
        df = query("""
            WITH store_sales AS (
                SELECT s.store_name, s.store_country, s.store_num_employees,
                       SUM(f.fct_net_sales_amt) AS net_sales
                FROM bl_dm.fct_sales_dd f
                JOIN bl_dm.dim_stores s ON s.store_surr_id = f.store_surr_id
                WHERE s.store_num_employees > 0
                GROUP BY 1, 2, 3)
            SELECT store_name, store_country, store_num_employees,
                   ROUND(net_sales::numeric, 0)::float AS net_sales,
                   ROUND((net_sales / store_num_employees)::numeric, 0)::float AS sales_per_employee,
                   RANK() OVER (ORDER BY net_sales / store_num_employees DESC) AS workload_rank
            FROM store_sales ORDER BY workload_rank""")
        if not df.empty:
            st.bar_chart(df, x="store_name", y="sales_per_employee")
    if df.empty:
        st.write(L["no_rows"])
    else:
        st.dataframe(df, hide_index=True, use_container_width=True)

# ---------------------------------------------------------------------
# Page: SQL injection lab
# ---------------------------------------------------------------------
elif page == "sql":
    st.title(L["sql_title"])
    st.write(L["sql_text"])

    # scratch table for the destructive attack (no real data involved)
    with closing(connect()) as conn, conn.cursor() as cur:
        cur.execute("CREATE TABLE IF NOT EXISTS bl_cl.demo_victim (id INT)")
        cur.execute("INSERT INTO bl_cl.demo_victim SELECT g FROM generate_series(1, 3) g "
                    "WHERE NOT EXISTS (SELECT 1 FROM bl_cl.demo_victim)")

    st.session_state.setdefault("country", "Germany")
    st.caption(L["presets"])
    cols = st.columns(len(L["preset_names"]))
    for col, name, value in zip(cols, L["preset_names"], L["presets_list"]):
        if col.button(name, use_container_width=True):
            st.session_state["country"] = value
    country = st.text_input(L["input"], key="country")

    left, right = st.columns(2)

    with left:
        st.subheader("❌ " + L["unsafe"])
        unsafe_sql = ("SELECT cust_name, cust_city, cust_country FROM bl_dm.dim_customers "
                      f"WHERE cust_country = '{country}'")
        st.caption(L["sent"])
        st.code(unsafe_sql, language="sql", wrap_lines=True)
        conn = connect(autocommit=False)
        try:
            with conn.cursor() as cur:
                cur.execute(unsafe_sql)                       # vulnerable on purpose
                rows = cur.fetchall() if cur.description else []
                cols_ = [d[0] for d in cur.description] if cur.description else ["result"]
                cur.execute("SELECT COUNT(*) FROM bl_cl.demo_victim")
                victim = cur.fetchone()[0]
            st.write(f"**{len(rows)}** {L['rows']}")
            if rows:
                st.dataframe(pd.DataFrame(rows, columns=cols_), hide_index=True, use_container_width=True, height=320)
            st.write(f"{L['victim']}: **{victim}** ({L['victim_was']} 3)")
        except psycopg2.Error as e:
            st.error(f"{L['err']}: {e.pgerror or e}")
        finally:
            conn.rollback()                                   # demo safety net
            conn.close()
        st.caption(L["rolled"])

    with right:
        st.subheader("✅ " + L["safe"])
        safe_sql = ("SELECT cust_name, cust_city, cust_country FROM bl_dm.dim_customers "
                    "WHERE cust_country = %s")
        st.caption(L["sent"])
        st.code(f"{safe_sql}\n-- {L['param']}: {country!r}", language="sql", wrap_lines=True)
        try:
            df = query(safe_sql, (country,))
            st.write(f"**{len(df)}** {L['rows']}")
            if not df.empty:
                st.dataframe(df, hide_index=True, use_container_width=True, height=320)
        except psycopg2.Error as e:
            st.error(f"{L['err']}: {e.pgerror or e}")

    with st.expander(L["etl_safe"]):
        st.write(L["etl_safe_text"])
        st.dataframe(query("""
            SELECT p.proname AS procedure_name,
                   pg_get_functiondef(p.oid) ~ 'quote_ident|%I|%L' AS uses_safe_quoting
            FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE n.nspname = 'bl_cl'
              AND p.proname IN ('p_load_fct_sales_month', 'p_load_fct_sales_window')"""),
            hide_index=True, use_container_width=True)
