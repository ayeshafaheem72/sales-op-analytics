-- Q3 (brief): Win rate by segment, and by product -- anywhere unusually
-- strong or weak?
--
-- Two separate breakdowns (segment, then product), same shape as
-- 02_rep_performance.sql: decided-only denominator, decided_count
-- surfaced so a low-volume slice doesn't get over-read.

WITH clean AS (
    SELECT DISTINCT opportunity_id, segment, product, outcome
    FROM opportunities
)

-- 3a. By segment
SELECT
    'segment' AS cut,
    segment AS value,
    SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)            AS won_count,
    SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END) AS decided_count,
    ROUND(
        100.0 * SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END), 0),
        1
    ) AS win_rate_pct
FROM clean
GROUP BY segment

UNION ALL

-- 3b. By product
SELECT
    'product' AS cut,
    product AS value,
    SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)            AS won_count,
    SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END) AS decided_count,
    ROUND(
        100.0 * SUM(CASE WHEN outcome = 'Won' THEN 1 ELSE 0 END)
        / NULLIF(SUM(CASE WHEN outcome IN ('Won', 'Lost') THEN 1 ELSE 0 END), 0),
        1
    ) AS win_rate_pct
FROM clean
GROUP BY product

ORDER BY cut, win_rate_pct ASC;

-- Expected (seed 42):
--   Segment: Strategic ~18.2%, SMB ~19.2%, Enterprise ~20.0%,
--     Mid-Market ~21.1% -- all within a few points of the ~19.9% blended
--     rate. No segment stands out; segment is not where the story is.
--   Product: Integration Suite ~11.1% on 631 decided deals -- the other
--     three products are ~21-23%. This is the clearest outlier in the
--     whole dataset: roughly half the win rate of every other product,
--     on enough volume to be a real pattern, not noise.
--
-- Follow-up worth running before recommending anything (see
-- 08_recommendation_support.sql): is Integration Suite's weak win rate
-- concentrated with Devon Pruitt (02_rep_performance.sql), or does it
-- hold up across every rep? If it holds up everywhere, it's a
-- product/pricing/competitive story, not a coaching story.
