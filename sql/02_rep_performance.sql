-- Q2 (brief): Win rate by rep -- broad spread, or concentrated in a few
-- people?
--
-- Cleaning decisions:
--   - Blank sales_rep rows are excluded from the leaderboard (NULLIF
--     turns '' into NULL, WHERE sales_rep IS NOT NULL drops them) --
--     they aren't a real rep and would otherwise show up as a phantom
--     16th "rep" with no name, which is a data-quality artifact, not a
--     performance signal.
--   - Denominator is decided deals (Won+Lost) per rep, same reasoning as
--     01_win_rate_and_pipeline.sql.
--   - decided_count is surfaced deliberately: a rep with a big win-rate
--     swing on 20 decided deals is noise, not signal. Don't rank on
--     win_rate_pct alone.

WITH clean AS (
    SELECT DISTINCT
        opportunity_id,
        NULLIF(TRIM(sales_rep), '') AS sales_rep,
        team,
        outcome
    FROM opportunities
)
SELECT
    sales_rep,
    team,
    SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)            AS won_count,
    SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END) AS decided_count,
    ROUND(
        100.0 * SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END), 0),
        1
    ) AS win_rate_pct
FROM clean
WHERE sales_rep IS NOT NULL
GROUP BY sales_rep, team
ORDER BY win_rate_pct ASC;

-- Reference line: blended win rate is ~19.9% (01_win_rate_and_pipeline.sql).
--
-- Expected (seed 42), sorted ascending:
--   Devon Pruitt   (Central) ~11.5% on 209 decided deals  <- outlier: ~200
--     deals is plenty of volume, so this is not noise. Roughly half the
--     blended rate, and it's the single lowest rep by a wide margin.
--   Ray Callahan   (Central) ~15.3% on 203 decided deals  <- below
--     blended rate, but the gap to Devon Pruitt is ~4x the gap from Ray
--     to the next rep up. Worth watching, not worth a headline -- don't
--     flag two "underperformers" when the data only supports one.
--   ... the remaining 13 reps cluster ~16.7%-25.8%, a normal-looking
--     spread with no second outlier.
--
-- Story: win rate is NOT evenly spread, but it's also not a broad
-- performance problem -- it's concentrated in one rep (Devon Pruitt), on
-- a sample size large enough to trust. Cross-check against 08 before
-- concluding it's a rep issue rather than a product mix issue.
