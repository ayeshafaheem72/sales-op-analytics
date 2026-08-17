-- Q4 (brief): Average sales-cycle length (created to close), and does it
-- differ meaningfully by segment? Where are deals taking longest?
--
-- Cleaning decisions:
--   - Only decided deals (Won+Lost) have a close_date at all (Open rows
--     are NULL by construction -- schema.md). Filtering to
--     close_date IS NOT NULL is belt-and-suspenders on top of the
--     outcome filter.
--   - Cycle length = julianday(close_date) - julianday(created_date).
--     Both are stored as clean ISO text with no dirty-data issues found
--     on close_date/created_date themselves (checked separately: no rows
--     have close_date < created_date), so no extra guarding needed here
--     beyond the outcome/duplicate handling already applied.
--   - Includes both Won and Lost in the cycle-length calc, since the
--     question is "how long do deals take to reach a decision," not
--     "how long do we take to win." Lost deals still consumed the cycle
--     time and are relevant to capacity planning.

WITH clean AS (
    SELECT DISTINCT
        opportunity_id, segment, outcome, created_date,
        NULLIF(TRIM(close_date), '') AS close_date
    FROM opportunities
)
SELECT
    segment,
    COUNT(*)                                                            AS decided_count,
    ROUND(AVG(julianday(close_date) - julianday(created_date)), 1)      AS avg_cycle_days,
    ROUND(MIN(julianday(close_date) - julianday(created_date)), 1)      AS min_cycle_days,
    ROUND(MAX(julianday(close_date) - julianday(created_date)), 1)      AS max_cycle_days
FROM clean
WHERE outcome IN ('Won', 'Lost') AND close_date IS NOT NULL
GROUP BY segment
ORDER BY avg_cycle_days DESC;

-- Overall (all segments blended) for the headline number:
-- SELECT ROUND(AVG(julianday(close_date) - julianday(created_date)), 1)
-- FROM clean WHERE outcome IN ('Won','Lost') AND close_date IS NOT NULL;

-- Expected (seed 42):
--   Enterprise    ~120.2 days  (665 decided deals)
--   Mid-Market    ~67.7 days
--   SMB           ~66.9 days
--   Strategic     ~66.3 days
--   Blended average lands around ~74-76 days, but that blend is
--   misleading on its own -- three segments cluster tightly around
--   ~66-68 days, and Enterprise alone runs ~1.8x longer than the rest.
--   A single blended "sales cycle" number hides this; the story only
--   shows up once you cut by segment. Enterprise is the segment to plan
--   capacity/forecast-timing around, not the average.
