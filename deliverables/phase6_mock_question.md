# Phase 6 — Cold Ask (Timed Mock)

From: CRO
To: Sales Ops
Re: Quick pipeline check before the board deck

I don't need the full quarterly review — just three things, and I need
them fast. SQL and a few sentences per point is fine, no need for the
full one-pager treatment this time.

1. **Is new pipeline creation trending up, flat, or down** over the last
   couple of quarters (by opportunity `created_date`)? Break it out by
   team — is any team's pipeline generation falling off while the others
   hold steady?

2. **How concentrated is our open pipeline in a small number of
   accounts?** What's the open pipeline value tied up in our single
   largest account, and what share of total open pipeline value sits in
   our top 10 accounts? If we lost our biggest account tomorrow, how big
   a dent is that?

3. **Does average won-deal size vary by rep in a way that isn't just
   explained by segment mix?** Deal size obviously varies a lot by
   segment by design — I want to know if any rep is winning
   disproportionately *small* deals relative to the segment mix they
   work, which would suggest they're chasing easy/small wins instead of
   working their full pipeline.

Same data source as before (`db/sales_ops.db`), same rules — it's still
raw, still has the ~3% dirty rows, your cleaning decisions from Phase 4
still apply here.
