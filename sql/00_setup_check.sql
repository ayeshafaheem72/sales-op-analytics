-- Phase 2: connection sanity checks only. No analysis here.
-- Run with: sqlite3 db/sales_ops.db < sql/00_setup_check.sql
-- or paste each statement into any SQLite client / notebook.

-- 1. Row count -- should be 5043 (5000 intended opportunities + seeded
--    literal duplicate-ID rows, on purpose -- see the schema reference).
SELECT COUNT(*) AS row_count FROM opportunities;

-- 2. Distinct sales reps -- there are 15 real reps, but if you see 16 here,
--    that's not a bug: some rows have a blank sales_rep from the seeded
--    dirty data, and SQLite counts '' as its own distinct value. A preview
--    of the kind of thing you'll need to handle in Phase 4.
SELECT COUNT(DISTINCT sales_rep) AS distinct_reps FROM opportunities;

-- 3. Peek at the raw shape of the table (first 5 rows, as-is, untouched).
SELECT * FROM opportunities LIMIT 5;
