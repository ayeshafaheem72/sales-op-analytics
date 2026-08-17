"""
Loads the raw opportunities CSV into a SQLite database, untouched.

No cleaning, no type coercion beyond what's needed to store the column,
no de-duplication. The whole point is that data/opportunities.csv and the
`opportunities` table are the same dirty data -- all shaping happens later,
in your SQL queries.

Run:
    python scripts/load_db.py
"""

import csv
import sqlite3

CSV_PATH = "data/opportunities.csv"
DB_PATH = "db/sales_ops.db"

SCHEMA = """
CREATE TABLE IF NOT EXISTS opportunities (
    opportunity_id TEXT,
    account_name   TEXT,
    sales_rep      TEXT,
    team           TEXT,
    segment        TEXT,
    product        TEXT,
    stage          TEXT,
    outcome        TEXT,
    created_date   TEXT,
    close_date     TEXT,
    amount         TEXT
);
"""


def main():
    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()
    cur.execute("DROP TABLE IF EXISTS opportunities")
    cur.execute(SCHEMA)

    with open(CSV_PATH, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        rows = [
            (
                r["opportunity_id"], r["account_name"], r["sales_rep"], r["team"],
                r["segment"], r["product"], r["stage"], r["outcome"],
                r["created_date"], r["close_date"], r["amount"],
            )
            for r in reader
        ]

    cur.executemany(
        "INSERT INTO opportunities VALUES (?,?,?,?,?,?,?,?,?,?,?)", rows
    )
    conn.commit()

    count = cur.execute("SELECT COUNT(*) FROM opportunities").fetchone()[0]
    print(f"Loaded {count} rows into {DB_PATH} (table: opportunities)")
    conn.close()


if __name__ == "__main__":
    main()
