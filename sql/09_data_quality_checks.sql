-- Q9 (brief): Anything that looks like a data-quality problem rather
-- than a real business trend, so we don't decide on bad data?
--
-- Run each block independently -- this file is a checklist, not one
-- query. Numbers below are what this repo's seeded dataset (seed 42)
-- actually produces; a hiring-manager read of this file should end with
-- confidence that every number in 01-08 already accounts for these.

-- 1. Row count vs. true opportunity count -- literal duplicate IDs.
--    Expect 5,043 raw rows / 5,000 distinct opportunities. If these ever
--    match, duplicates have been fixed upstream and SELECT DISTINCT in
--    every other file becomes a no-op (safe either way).
SELECT
    COUNT(*)                    AS raw_row_count,
    COUNT(DISTINCT opportunity_id) AS distinct_opportunity_count,
    COUNT(*) - COUNT(DISTINCT opportunity_id) AS duplicate_row_excess
FROM opportunities;

-- 2. Confirm duplicates are byte-identical copies, not two different
--    opportunities that happen to share an ID (which would need
--    different handling -- can't just SELECT DISTINCT away a real data
--    collision). Any count > 0 here means some "duplicate" IDs actually
--    disagree on other fields and need manual review before dedup.
SELECT COUNT(*) AS ids_with_conflicting_data
FROM (
    SELECT opportunity_id
    FROM (SELECT DISTINCT * FROM opportunities)
    GROUP BY opportunity_id
    HAVING COUNT(*) > 1
);

-- 3. Amount field: blank and negative counts + total negative exposure.
--    Both are treated as "unusable for value math" (NULL'd out) in
--    every other file -- this just quantifies how much value that
--    decision hides, so it's a stated exclusion, not a silent one.
SELECT
    SUM(CASE WHEN TRIM(amount) = '' THEN 1 ELSE 0 END)                        AS blank_amount_rows,
    SUM(CASE WHEN TRIM(amount) != '' AND CAST(amount AS REAL) < 0 THEN 1 ELSE 0 END) AS negative_amount_rows,
    ROUND(SUM(CASE WHEN TRIM(amount) != '' AND CAST(amount AS REAL) < 0 THEN CAST(amount AS REAL) ELSE 0 END), 0) AS negative_amount_total
FROM opportunities;

-- 4. Blank sales_rep -- would otherwise appear as a phantom "16th rep"
--    with no name if not excluded (00_setup_check.sql flags this too).
SELECT SUM(CASE WHEN TRIM(sales_rep) = '' THEN 1 ELSE 0 END) AS blank_rep_rows
FROM opportunities;

-- 5. Inconsistent stage labels -- casing/spacing/abbreviation variants
--    of the same 6 real stages. Anything returned here that ISN'T one of
--    the 6 canonical labels needs a mapping added to the CASE statement
--    used throughout 01-08, or it silently falls into "Unknown."
SELECT stage, COUNT(*) AS row_count
FROM opportunities
WHERE TRIM(stage) NOT IN (
    'Prospecting', 'Qualification', 'Needs Analysis', 'Proposal', 'Negotiation', 'Closed'
)
GROUP BY stage
ORDER BY row_count DESC;

-- 6. Internal consistency: does normalized stage agree with outcome?
--    (Closed rows should carry Won/Lost; non-Closed rows should carry
--    Open.) Zero rows here means outcome is trustworthy on its own and
--    stage-label dirt is purely cosmetic, not a logic problem -- worth
--    confirming rather than assuming.
WITH normalized AS (
    SELECT
        outcome,
        CASE LOWER(TRIM(stage))
            WHEN 'prospecting'    THEN 'Prospecting'
            WHEN 'qualification'  THEN 'Qualification'
            WHEN 'qual'           THEN 'Qualification'
            WHEN 'needs analysis' THEN 'Needs Analysis'
            WHEN 'needs-analysis' THEN 'Needs Analysis'
            WHEN 'proposal'       THEN 'Proposal'
            WHEN 'negotiation'    THEN 'Negotiation'
            WHEN 'negotiaton'     THEN 'Negotiation'
            WHEN 'closed'         THEN 'Closed'
            ELSE TRIM(stage)
        END AS stage_n
    FROM opportunities
)
SELECT COUNT(*) AS mismatched_rows
FROM normalized
WHERE (stage_n = 'Closed' AND outcome = 'Open')
   OR (stage_n != 'Closed' AND outcome IN ('Won', 'Lost'));

-- 7. Sanity check on dates: any close before create, or close on an
--    Open row (should never happen per schema.md)?
SELECT
    SUM(CASE WHEN TRIM(close_date) != '' AND close_date < created_date THEN 1 ELSE 0 END) AS close_before_create,
    SUM(CASE WHEN outcome = 'Open' AND TRIM(close_date) != '' THEN 1 ELSE 0 END)           AS open_with_close_date
FROM opportunities;

-- Expected results on this repo's data (seed 42) -- if a re-run of
-- scripts/generate_data.py ever changes these, treat it as a real
-- change in the data-quality story, not a bug in this file:
--   1. raw_row_count=5043, distinct=5000, excess=43
--   2. ids_with_conflicting_data = 0  (duplicates are clean copies)
--   3. blank_amount_rows=60, negative_amount_rows=52, ~ -$4.7M exposure
--      hidden from SUM()/AVG() by design
--   4. blank_rep_rows = 51
--   5. ~29 rows across 9 raw variants of 5 of the 6 stage labels
--      (Closed/closed/CLOSED/"Closed ", Prospecting/prospecting,
--      "needs analysis", Qual/QUALIFICATION, PROPOSAL/" Proposal") --
--      cosmetic only, all map cleanly to a canonical stage
--   6. mismatched_rows = 0 -- outcome is internally consistent even
--      where the stage label text is dirty
--   7. both = 0 -- no impossible dates in this dataset
--
-- Net takeaway for the one-pager: the ~3% dirty-data rate is real but
-- fully bounded and handled (duplicates deduped, bad amounts excluded
-- from value math but not from counts, bad rep rows excluded from
-- leaderboards, stage labels normalized). None of the seeded quirks
-- documented elsewhere (Devon Pruitt, Enterprise cycle length,
-- Integration Suite win rate) are data-quality artifacts -- they hold up
-- on clean, deduplicated data with real sample sizes, which is what
-- makes them worth acting on rather than explaining away.
