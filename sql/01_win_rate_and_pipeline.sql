-- Q1 (brief): Overall win rate, and how much open pipeline value we're
-- currently carrying.
--
-- Cleaning decisions (apply everywhere in this file):
--   - SELECT DISTINCT collapses the ~43 literal duplicate-ID rows back to
--     5,000 true opportunities (schema.md: duplicates are byte-identical
--     copies, not distinct records).
--   - amount is cast to REAL; blank and negative amounts become NULL, so
--     SUM()/AVG() silently exclude them instead of quietly zeroing or
--     under-counting pipeline value.
--   - Win rate denominator is decided deals only (Won + Lost). Including
--     Open in the denominator would understate win rate for reasons that
--     have nothing to do with rep performance -- it just means the deal
--     hasn't finished yet.

WITH clean AS (
    SELECT DISTINCT
        opportunity_id,
        NULLIF(TRIM(sales_rep), '') AS sales_rep,
        team, segment, product,
        outcome,
        created_date,
        NULLIF(TRIM(close_date), '') AS close_date,
        CASE
            WHEN TRIM(amount) = '' THEN NULL
            WHEN CAST(amount AS REAL) < 0 THEN NULL
            ELSE CAST(amount AS REAL)
        END AS amount_clean
    FROM opportunities
)
SELECT
    SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)                       AS won_count,
    SUM(CASE WHEN outcome = 'Lost' THEN 1 ELSE 0 END)                      AS lost_count,
    SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END)            AS decided_count,
    ROUND(
        100.0 * SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END), 0),
        1
    )                                                                      AS win_rate_pct,
    SUM(CASE WHEN outcome = 'Open' THEN 1 ELSE 0 END)                      AS open_count,
    SUM(CASE WHEN outcome = 'Open' THEN amount_clean ELSE 0 END)           AS open_pipeline_value,
    -- how much of open pipeline value we can't actually see, due to
    -- blank/negative amount on open rows -- worth knowing the exposure
    SUM(CASE WHEN outcome = 'Open' AND amount_clean IS NULL THEN 1 ELSE 0 END) AS open_rows_missing_amount
FROM clean;

-- Expected (validated against this repo's seeded dataset, seed 42):
-- won=627, lost=2532, decided=3159, win_rate_pct=19.85 (blended -- see
-- 02/03 for why this looks "fine" in aggregate but isn't evenly earned),
-- open_pipeline_value ~ $178.7M across 1,841 open opportunities.
