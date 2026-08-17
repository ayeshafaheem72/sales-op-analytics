-- Q7 (brief): Is pipeline coverage healthy relative to what we need to
-- hit next quarter, or are we thin anywhere -- by team, segment, or rep?
--
-- ASSUMPTION (no quota/target field exists in this dataset -- schema.md
-- has no such column, so this has to be a documented judgment call, not
-- a query on ground truth): next quarter's target is proxied by
-- trailing-90-day actual Won bookings (i.e. "can we at least repeat what
-- we just closed"). Coverage ratio = open pipeline value / that proxy
-- target. A commonly used sales-ops rule of thumb is that healthy
-- coverage is roughly 3-4x target (since not all pipeline converts) --
-- used here only as a reference line, not as a number pulled from this
-- data.
--
-- CAVEAT: at the team/segment level, trailing-90-day Won$ is a large
-- enough sample to trust as a denominator. At the rep level it is NOT --
-- individual reps close as few as 5-17 deals in a 90-day window, so a
-- rep's coverage ratio swings wildly (6x-68x in this dataset) based on
-- which few deals happened to land recently, not real pipeline health.
-- Report rep-level coverage directionally only, with won_count_90d shown
-- alongside so a thin ratio built on 5 deals doesn't get over-read.

WITH clean AS (
    SELECT DISTINCT
        opportunity_id,
        NULLIF(TRIM(sales_rep), '') AS sales_rep,
        team, segment, outcome, close_date,
        CASE
            WHEN TRIM(amount) = '' THEN NULL
            WHEN CAST(amount AS REAL) < 0 THEN NULL
            ELSE CAST(amount AS REAL)
        END AS amount_clean
    FROM opportunities
)

-- 7a. By team
SELECT
    'team' AS cut, team AS value,
    ROUND(SUM(CASE WHEN outcome = 'Open' THEN amount_clean ELSE 0 END), 0) AS open_pipeline_value,
    SUM(CASE WHEN outcome = 'Won' AND julianday('2026-08-17') - julianday(close_date) <= 90 THEN 1 ELSE 0 END) AS won_count_90d,
    ROUND(SUM(CASE WHEN outcome = 'Won' AND julianday('2026-08-17') - julianday(close_date) <= 90 THEN amount_clean ELSE 0 END), 0) AS target_proxy_90d,
    ROUND(
        SUM(CASE WHEN outcome = 'Open' THEN amount_clean ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome = 'Won' AND julianday('2026-08-17') - julianday(close_date) <= 90 THEN amount_clean ELSE 0 END), 0),
        1
    ) AS coverage_ratio
FROM clean
GROUP BY team

UNION ALL

-- 7b. By segment
SELECT
    'segment', segment,
    ROUND(SUM(CASE WHEN outcome = 'Open' THEN amount_clean ELSE 0 END), 0),
    SUM(CASE WHEN outcome = 'Won' AND julianday('2026-08-17') - julianday(close_date) <= 90 THEN 1 ELSE 0 END),
    ROUND(SUM(CASE WHEN outcome = 'Won' AND julianday('2026-08-17') - julianday(close_date) <= 90 THEN amount_clean ELSE 0 END), 0),
    ROUND(
        SUM(CASE WHEN outcome = 'Open' THEN amount_clean ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome = 'Won' AND julianday('2026-08-17') - julianday(close_date) <= 90 THEN amount_clean ELSE 0 END), 0),
        1
    )
FROM clean
GROUP BY segment

UNION ALL

-- 7c. By rep (directional only -- see caveat above)
SELECT
    'rep', sales_rep,
    ROUND(SUM(CASE WHEN outcome = 'Open' THEN amount_clean ELSE 0 END), 0),
    SUM(CASE WHEN outcome = 'Won' AND julianday('2026-08-17') - julianday(close_date) <= 90 THEN 1 ELSE 0 END),
    ROUND(SUM(CASE WHEN outcome = 'Won' AND julianday('2026-08-17') - julianday(close_date) <= 90 THEN amount_clean ELSE 0 END), 0),
    ROUND(
        SUM(CASE WHEN outcome = 'Open' THEN amount_clean ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome = 'Won' AND julianday('2026-08-17') - julianday(close_date) <= 90 THEN amount_clean ELSE 0 END), 0),
        1
    )
FROM clean
WHERE sales_rep IS NOT NULL
GROUP BY sales_rep

ORDER BY cut, coverage_ratio ASC;

-- Expected (seed 42):
--   Team: East ~9.2x, West ~10.6x, Central ~10.9x -- all comfortably
--   above the 3-4x rule-of-thumb, and close together. No team is thin.
--   Segment: Enterprise ~7.7x is the lowest, Strategic ~14.8x the
--   highest -- both still well above 3-4x. Nowhere is genuinely thin on
--   *volume*.
--   Rep: ratios scatter from ~6x to ~68x purely on 90-day sample noise
--   (see caveat) -- don't report this cut without the won_count_90d
--   context column next to it.
--
-- Bottom-line story for Q7: coverage is not a volume problem anywhere.
-- Every cut clears typical healthy-coverage thresholds by a wide margin.
-- That reframes the plan-time question: the constraint next quarter is
-- conversion efficiency (see 02, 03, 08), not pipeline generation.
