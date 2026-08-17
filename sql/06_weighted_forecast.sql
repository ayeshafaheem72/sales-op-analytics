-- Q6 (brief): Apply win-rate-by-stage to the value sitting in each open
-- stage -> a realistic weighted forecast. Compare to recent actual
-- closed bookings.
--
-- WHY THIS ISN'T A SIMPLE GROUP BY: this table has no historical
-- record of "this closed deal was in Proposal before it closed" --
-- every closed row's stage is just 'Closed' (see schema.md / the
-- caveat in 05_funnel_conversion.sql). So there's no empirical
-- win-rate-by-stage sitting in the data to join against directly.
--
-- What we CAN observe is the stage-to-stage advancement rate from
-- 05_funnel_conversion.sql (Part B) -- e.g. of everything that reached
-- Qualification, what fraction also reached Needs Analysis. Chaining
-- those forward from a given stage through to Closed, then multiplying
-- by the overall win rate at Closed, gives a defensible proxy for
-- "probability this stage's pipeline eventually closes Won": later
-- stages sit closer to the blended win rate, earlier stages are
-- discounted below it. That's the standard shape of a real
-- weighted-pipeline model, built only from observed data -- no
-- assumed/external probabilities.
-- Same monotonic-stage caveat as 05 applies: treat this as directional,
-- not an audited forecast.

WITH clean AS (
    SELECT DISTINCT
        opportunity_id, outcome,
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
        END AS stage,
        close_date,
        CASE
            WHEN TRIM(amount) = '' THEN NULL
            WHEN CAST(amount AS REAL) < 0 THEN NULL
            ELSE CAST(amount AS REAL)
        END AS amount_clean
    FROM opportunities
),
ranked AS (
    SELECT *,
        CASE stage
            WHEN 'Prospecting' THEN 1 WHEN 'Qualification' THEN 2
            WHEN 'Needs Analysis' THEN 3 WHEN 'Proposal' THEN 4
            WHEN 'Negotiation' THEN 5 WHEN 'Closed' THEN 6
        END AS stage_ord
    FROM clean
),
reached AS (
    SELECT 1 AS stage_ord, COUNT(*) AS n FROM ranked WHERE stage_ord >= 1
    UNION ALL SELECT 2, COUNT(*) FROM ranked WHERE stage_ord >= 2
    UNION ALL SELECT 3, COUNT(*) FROM ranked WHERE stage_ord >= 3
    UNION ALL SELECT 4, COUNT(*) FROM ranked WHERE stage_ord >= 4
    UNION ALL SELECT 5, COUNT(*) FROM ranked WHERE stage_ord >= 5
    UNION ALL SELECT 6, COUNT(*) FROM ranked WHERE stage_ord >= 6
),
steps AS (
    -- step_rate = fraction of the prior stage that advanced to this one
    SELECT stage_ord, n, 1.0 * n / LAG(n) OVER (ORDER BY stage_ord) AS step_rate
    FROM reached
),
forward AS (
    -- cumulative product of every step_rate strictly after this stage
    -- = P(eventually reach Closed | currently at this stage)
    SELECT s1.stage_ord,
        (SELECT EXP(SUM(LN(s2.step_rate)))
         FROM steps s2 WHERE s2.stage_ord > s1.stage_ord) AS forward_to_closed
    FROM steps s1
),
overall_win AS (
    SELECT 1.0 * SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)
         / SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END) AS wr
    FROM clean
),
stage_prob AS (
    SELECT f.stage_ord, f.forward_to_closed * ow.wr AS p_win
    FROM forward f, overall_win ow
    WHERE f.stage_ord < 6   -- Closed has no "forward" stage; it's already decided
),
open_by_stage AS (
    SELECT stage,
        SUM(amount_clean) AS open_value,
        CASE stage
            WHEN 'Prospecting' THEN 1 WHEN 'Qualification' THEN 2
            WHEN 'Needs Analysis' THEN 3 WHEN 'Proposal' THEN 4
            WHEN 'Negotiation' THEN 5
        END AS stage_ord
    FROM clean
    WHERE outcome = 'Open'
    GROUP BY stage
)
SELECT
    o.stage,
    o.open_value,
    ROUND(100 * sp.p_win, 1)                AS implied_win_prob_pct,
    ROUND(o.open_value * sp.p_win, 0)        AS weighted_forecast_value
FROM open_by_stage o
JOIN stage_prob sp ON sp.stage_ord = o.stage_ord
ORDER BY o.stage_ord;

-- Run separately (or UNION onto the above) for the comparison point --
-- actual Won bookings in the trailing 90 days, using the dataset's own
-- max close_date as "today" (this dataset's generator fixes "today" at
-- 2026-08-17; swap in DATE('now') for a live system):
--
-- SELECT SUM(amount_clean) AS won_last_90_days
-- FROM clean
-- WHERE outcome = 'Won'
--   AND julianday('2026-08-17') - julianday(close_date) <= 90;

-- Expected (seed 42):
--   Stage-implied win probability rises from ~12.5% (Prospecting) to
--   ~19.0% (Negotiation) -- sensible monotonic shape, converging toward
--   the ~19.9% blended win rate as deals get closer to a decision.
--   Weighted forecast totals ~$26.4M across ~$178.7M of raw open
--   pipeline (i.e. ~14.8 cents on the dollar) -- vs. ~$17.5M actually
--   closed-Won in the trailing 90 days. The weighted forecast is
--   meaningfully above the recent run-rate, largely because so much of
--   open pipeline value sits in early, low-probability stages (see Part
--   A of 05_funnel_conversion.sql) -- a volume story more than a
--   forecast-accuracy story.
