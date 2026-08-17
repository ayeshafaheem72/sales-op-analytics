# Schema reference

Database: `db/sales_ops.db` (SQLite)
Single table: `opportunities` — one row per opportunity, loaded verbatim
from `data/opportunities.csv`. Nothing has been cleaned.

| Column           | Type (as stored) | Notes |
|------------------|-------------------|-------|
| `opportunity_id` | TEXT              | Not guaranteed unique — see data quality notes below. |
| `account_name`   | TEXT              | Company name. Accounts can have more than one opportunity. |
| `sales_rep`      | TEXT              | Full name. Can be blank. |
| `team`           | TEXT              | One of 3 sales teams. |
| `segment`        | TEXT              | One of 4 customer segments. |
| `product`        | TEXT              | One of 4 products. |
| `stage`          | TEXT              | Funnel stage. Label casing/spacing is inconsistent in places. |
| `outcome`        | TEXT              | `Won`, `Lost`, or `Open`. Only `Closed`-stage rows have `Won`/`Lost`. |
| `created_date`   | TEXT (ISO `YYYY-MM-DD`) | Date the opportunity was created. |
| `close_date`     | TEXT (ISO `YYYY-MM-DD`) or empty | Empty for opportunities still open. |
| `amount`         | TEXT              | Deal value. Stored as text on purpose — some values are blank, some are negative, so casting is your job, not the loader's. |

## Data quality — known, unfixed issues

This is raw data. Before trusting any aggregate, you should expect (and
handle) at least:

- **Blank `amount`** on some rows.
- **Negative `amount`** on some rows (data-entry errors, not refunds).
- **Blank `sales_rep`** on some rows.
- **Inconsistent `stage` labels** — casing, stray spaces, and abbreviations
  of the same underlying stage (e.g. `Closed` vs `closed` vs `CLOSED `).
- **Duplicate `opportunity_id` values** — a small number of IDs appear more
  than once in the table.

Whether and how to fix each of these depends on the question you're
answering — that judgment call is part of the exercise. Don't fix things
that don't affect the query you're writing.

There are more seeded patterns beyond the list above (rep/segment/product
level effects). Those are intentionally not documented here — that's what
Phase 6 is for.
