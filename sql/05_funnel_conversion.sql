-- Q5 (brief): Where in the funnel are deals stalling or falling out?
-- Stage-to-stage conversion, not just an overall win rate.
--
-- IMPORTANT DATA-SHAPE CAVEAT (read before trusting part B below):
-- This table is a point-in-time snapshot -- one `stage` value per
-- opportunity, no stage-history log. There's no record of which earlier
-- stages a Closed deal actually passed through. So "stage-to-stage
-- conversion" here is necessarily an approximation built on the
-- assumption that stage order is monotonic (every opportunity is
-- treated as having "reached" every stage at or below its current one).
-- That's a standard technique when history isn't available, but it is
-- NOT the same as a true cohort-tracked funnel, and it will understate
-- attrition for any deal that was lost early without visibly moving
-- through later stages. Part A (current open-pipeline stage mix) is the
-- part of this file with no modeling assumption attached -- lead with
-- that, treat Part B as directional.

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
        CASE
            WHEN TRIM(amount) = '' THEN NULL
            WHEN CAST(amount AS REAL) < 0 THEN NULL
            ELSE CAST(amount AS REAL)
        END AS amount_clean
    FROM opportunities
)

-- Part A: where is currently-OPEN pipeline sitting right now? This is a
-- plain fact about today's pipeline, no monotonic-stage assumption
-- required -- the cleanest "where are deals stalling" signal available.
SELECT
    'A: open pipeline by stage' AS part,
    stage,
    COUNT(*)          AS open_count,
    SUM(amount_clean) AS open_value
FROM clean
WHERE outcome = 'Open'
GROUP BY stage
ORDER BY
    CASE stage
        WHEN 'Prospecting' THEN 1 WHEN 'Qualification' THEN 2
        WHEN 'Needs Analysis' THEN 3 WHEN 'Proposal' THEN 4
        WHEN 'Negotiation' THEN 5
    END;

-- Part B: approximate stage-to-stage conversion, "reached this stage or
-- later" / "reached the prior stage or later," across ALL opportunities
-- (open + closed), using current stage as a monotonic-progress proxy
-- (see caveat above).
WITH clean AS (
    SELECT DISTINCT
        opportunity_id,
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
        END AS stage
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
    SELECT 1 AS stage_ord, 'Prospecting' AS stage_label, COUNT(*) AS reached_or_beyond FROM ranked WHERE stage_ord >= 1
    UNION ALL
    SELECT 2, 'Qualification',   COUNT(*) FROM ranked WHERE stage_ord >= 2
    UNION ALL
    SELECT 3, 'Needs Analysis',  COUNT(*) FROM ranked WHERE stage_ord >= 3
    UNION ALL
    SELECT 4, 'Proposal',        COUNT(*) FROM ranked WHERE stage_ord >= 4
    UNION ALL
    SELECT 5, 'Negotiation',     COUNT(*) FROM ranked WHERE stage_ord >= 5
    UNION ALL
    SELECT 6, 'Closed',          COUNT(*) FROM ranked WHERE stage_ord >= 6
)
SELECT
    'B: approx stage funnel' AS part,
    stage_label,
    reached_or_beyond,
    ROUND(
        100.0 * reached_or_beyond
        / LAG(reached_or_beyond) OVER (ORDER BY stage_ord),
        1
    ) AS pct_of_prior_stage
FROM reached
ORDER BY stage_ord;

-- Expected (seed 42):
--   Part A -- open pipeline value is heavily front-loaded: Prospecting
--   ~614 deals / ~$60.4M vs. Negotiation ~141 deals / ~$12.6M. That's
--   expected shape for a funnel, but also means most of the *value*
--   sitting in pipeline is still early and unqualified -- relevant
--   context for 06's weighted forecast and 07's coverage read.
--
--   Part B -- reached-or-beyond drops ~5,000 -> ~4,386 -> ~3,909 ->
--   ~3,522 -> ~3,300 -> ~3,159, i.e. ~88-96% "conversion" at every step.
--   Notice these steps are all close together with no sharp cliff --
--   given the caveat above, don't over-read a specific stage as "the"
--   bottleneck from Part B alone. The real, trustworthy stalling signal
--   in this dataset is Part A's value concentration in early stages,
--   not a dramatic single-stage drop-off in Part B.
