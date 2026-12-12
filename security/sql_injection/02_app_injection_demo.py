"""
02_app_injection_demo.py
Global Fashion Retail - SQL injection through an application input box.

Install:  pip install psycopg2-binary
Run:      python 02_app_injection_demo.py
Connection settings come from environment variables (defaults below):
    PGHOST, PGPORT, PGDATABASE, PGUSER, PGPASSWORD

Inputs to type during the demo:
    Germany                                   -> normal search
    ' OR '1'='1                               -> returns every customer
    x' UNION ALL SELECT cust_name, cust_email, cust_phone FROM bl_dm.dim_customers --
                                              -> steals e-mails / phone numbers
    x'; DELETE FROM bl_cl.demo_victim; --     -> stacked query destroys data
"""
import os
import psycopg2


def connect():
    return psycopg2.connect(
        host=os.getenv("PGHOST", "localhost"),
        port=os.getenv("PGPORT", "5432"),
        dbname=os.getenv("PGDATABASE", "postgres"),
        user=os.getenv("PGUSER", "postgres"),
        password=os.getenv("PGPASSWORD", ""),
    )


def search_unsafe(conn, country):
    # VULNERABLE: user text becomes part of the SQL code
    sql = ("SELECT cust_name, cust_city, cust_country "
           "FROM bl_dm.dim_customers "
           f"WHERE cust_country = '{country}'")
    print(f"\n[SQL sent to database]\n{sql}\n")
    with conn.cursor() as cur:
        cur.execute(sql)
        return cur.fetchall() if cur.description else []


def search_safe(conn, country):
    # SAFE: SQL text is fixed, the value travels separately as a parameter
    sql = ("SELECT cust_name, cust_city, cust_country "
           "FROM bl_dm.dim_customers "
           "WHERE cust_country = %s")
    print(f"\n[SQL sent to database]\n{sql}\n[parameter] {country!r}\n")
    with conn.cursor() as cur:
        cur.execute(sql, (country,))
        return cur.fetchall()


def victim_count(conn):
    with conn.cursor() as cur:
        cur.execute("SELECT count(*) FROM bl_cl.demo_victim")
        return cur.fetchone()[0]


def main():
    conn = connect()
    conn.autocommit = True
    while True:
        print("\n=== Global Fashion Retail - Customer Report ===")
        print("1) Search customers by country  (UNSAFE version)")
        print("2) Search customers by country  (SAFE version)")
        print("3) Show rows in bl_cl.demo_victim")
        print("0) Exit")
        choice = input("> ").strip()
        if choice == "0":
            break
        if choice == "3":
            print(f"demo_victim rows: {victim_count(conn)}")
            continue
        if choice not in ("1", "2"):
            continue
        country = input("Country: ")
        try:
            rows = search_unsafe(conn, country) if choice == "1" else search_safe(conn, country)
            for r in rows:
                print("  ", " | ".join(str(v) for v in r))
            print(f"({len(rows)} rows)")
        except psycopg2.Error as e:
            print(f"Database error: {e.pgerror or e}")
    conn.close()


if __name__ == "__main__":
    main()
