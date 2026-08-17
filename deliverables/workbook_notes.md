# Phase 5 — Narrative Workbook

**File:** [`sales_ops_pipeline_review.xlsx`](sales_ops_pipeline_review.xlsx)

Built as an Excel workbook rather than a live Google Sheet, since this was
generated offline without access to a Google account — everything else
about it (structure, formulas, charts) matches what Phase 5 asks for and
opens cleanly in Google Sheets via File > Import if a live Sheet is
wanted. Sourced from `exports/*.csv`, which come from the queries in
`sql/01`-`sql/09`.

## Tabs

| Tab | Content |
|---|---|
| Summary | Headline metrics, recommendation, 5 key findings — the one-page read |
| Rep Performance | Win rate by rep, chart, Devon Pruitt flagged |
| Segment & Product | Win rate by segment and by product, two charts, Integration Suite flagged |
| Sales Cycle | Avg/min/max cycle days by segment, chart, Enterprise flagged |
| Funnel & Pipeline | Open pipeline by stage (value + %), approximate stage-to-stage funnel |
| Forecast & Coverage | Stage-weighted forecast vs. trailing-90-day actual bookings; coverage ratio by team/segment/rep |
| Data Quality | Dirty-data checklist and counts |

## How it's built

- Raw counts/values (won, decided, open value, stage probabilities, etc.)
  are entered as inputs (blue font) — these are the same numbers the SQL
  queries in `sql/` produce.
- Every rate, ratio, and total on top of those inputs is a live Excel
  formula (e.g. win rate = `=won/decided`, coverage = `=open_value/target`),
  not a pasted-in number — so the sheet recalculates if the underlying
  counts ever change.
- No LibreOffice was available in the build environment to pre-recalculate
  cached formula values, so cells may show blank/0 the instant the file is
  generated — Excel and Google Sheets both recalculate automatically on
  open, so this resolves itself the first time the file is opened normally.

## Still open — Phase 6

Phase 6 (a timed mock assessment on a question not seen during Phases
3-5) hasn't been run. It needs a held-out question the analyst hasn't
seen yet, which is a separate input from anything in this repo — not
something to generate from the existing brief/SQL/workbook without
defeating the point of doing it cold.
