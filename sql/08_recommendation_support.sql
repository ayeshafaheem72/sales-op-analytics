-- Q8 (brief): "Where should we focus, and why" needs one more check
-- before it's defensible -- 02_rep_performance.sql found an
-- underperforming rep (Devon Pruitt) and 03_segment_product_performance.sql
-- found an underperforming product (Integration Suite). Before
-- recommending anything, find out whether these are the SAME problem
-- (Devon happens to sell a lot of a bad-fit product) or TWO SEPARATE
-- problems (a rep issue and a product issue that both need addressing).
-- A recommendation that treats one as the other wastes a quarter fixing
-- the wrong thing.

WITH clean AS (
    SELECT DISTINCT
        opportunity_id, NULLIF(TRIM(sales_rep), '') AS sales_rep, product, outcome
    FROM opportunities
)

-- 8a. Devon Pruitt: Integration Suite vs. everything else he sells.
-- If his rate on non-Integration-Suite deals is still far below
-- baseline (~20%), the problem is the rep, not the product mix he
-- happens to carry.
SELECT
    'Devon Pruitt, Integration Suite' AS slice,
    SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)            AS won,
    SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END) AS decided,
    ROUND(100.0 * SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END), 0), 1) AS win_rate_pct
FROM clean WHERE sales_rep = 'Devon Pruitt' AND product = 'Integration Suite'

UNION ALL

SELECT
    'Devon Pruitt, other products',
    SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END),
    SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END),
    ROUND(100.0 * SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END), 0), 1)
FROM clean WHERE sales_rep = 'Devon Pruitt' AND product != 'Integration Suite'

UNION ALL

-- 8b. Integration Suite: Devon Pruitt vs. every other rep.
-- If it's still far below baseline once Devon is excluded, the problem
-- is the product, not one rep's handling of it.
SELECT
    'Integration Suite, all other reps',
    SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END),
    SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END),
    ROUND(100.0 * SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END), 0), 1)
FROM clean WHERE product = 'Integration Suite' AND (sales_rep != 'Devon Pruitt' OR sales_rep IS NULL);

-- Expected (seed 42):
--   Devon Pruitt on Integration Suite:      8/44  won  = ~18.2%
--   Devon Pruitt on everything else:       16/165 won  = ~9.7%
--   Integration Suite, excluding Devon:    62/587 won  = ~10.6%
--
-- Reading: Devon is actually *better* on Integration Suite than on his
-- other deals, and Integration Suite is just as weak (~10.6%) with
-- Devon removed entirely as it is overall (~11.1%, 03). These are two
-- INDEPENDENT problems, not one compounding issue -- confirms both
-- 02_rep_performance.sql and 03_segment_product_performance.sql findings
-- stand on their own and both need separate action:
--   1. Coach/audit Devon Pruitt's discovery-to-close process specifically
--      (rep-level, ~200+ decided deals of signal, holds up across his
--      entire book -- not a product artifact).
--   2. Review Integration Suite's competitive position, pricing, or
--      pitch (product-level, holds up across every rep who sells it --
--      not a training gap for any one person).
-- That's the "concrete, not generic" recommendation the brief (Q8) asks
-- for, and it's falsifiable: if either number above didn't hold up,
-- the recommendation would change.
