import os
import pandas as pd

US_PATH = "/Users/macbookairm4/dwh_data/dataset_source1_US.csv"
INTL_PATH = "/Users/macbookairm4/dwh_data/dataset_source2_INTL.csv"
OUT_DIR = "/Users/macbookairm4/dwh_data/split/"
SPLIT_PCT = 0.95

os.makedirs(OUT_DIR, exist_ok=True)


def split_by_date(path, prefix):
    df = pd.read_csv(path, dtype=str, keep_default_na=False)
    df["_dt"] = pd.to_datetime(df["transaction_date"], errors="coerce")
    df = df.sort_values("_dt").reset_index(drop=True)

    cutoff_idx = int(len(df) * SPLIT_PCT)
    cutoff_date = df.loc[cutoff_idx, "_dt"]

    initial = df[df["_dt"] < cutoff_date].drop(columns="_dt")
    increment = df[df["_dt"] >= cutoff_date].drop(columns="_dt")

    initial.to_csv(f"{OUT_DIR}{prefix}_initial_95.csv", index=False)
    increment.to_csv(f"{OUT_DIR}{prefix}_increment_5.csv", index=False)

    print(f"{prefix}: total={len(df)}  initial={len(initial)}  increment={len(increment)}  cutoff_date={cutoff_date.date()}")
    return initial, increment


us_initial, us_increment = split_by_date(US_PATH, "us")
intl_initial, intl_increment = split_by_date(INTL_PATH, "intl")

emp_row = us_initial[us_initial["emp_position"].str.strip() != ""].iloc[0]
emp_id = emp_row["employee_id"]
old_position = emp_row["emp_position"]
new_position = "Store Manager" if old_position != "Store Manager" else "Senior Sales Associate"

candidates = us_increment[us_increment["employee_id"] == emp_id]
if not candidates.empty:
    winning_idx = candidates["invoice_id"].astype(str).idxmax()
    demo_row = us_increment.loc[[winning_idx]].copy()
else:
    demo_row = us_initial[us_initial["employee_id"] == emp_id].iloc[[0]].copy()
    demo_row["transaction_date"] = us_increment["transaction_date"].max()
    demo_row["invoice_id"] = demo_row["invoice_id"].astype(str) + "-SCD2DEMO"

demo_row["emp_position"] = new_position

us_increment_with_scd2 = us_increment.copy()
if not candidates.empty:
    us_increment_with_scd2.loc[winning_idx, "emp_position"] = new_position
else:
    us_increment_with_scd2 = pd.concat([us_increment_with_scd2, demo_row], ignore_index=True)
us_increment_with_scd2.to_csv(f"{OUT_DIR}us_increment_5_with_scd2.csv", index=False)

print(f"SCD2 demo row engineered:")
print(f"  employee_id = {emp_id}")
print(f"  old emp_position = '{old_position}'")
print(f"  new emp_position = '{new_position}'")
print(f"  invoice_id used = {demo_row['invoice_id'].values[0]}")
