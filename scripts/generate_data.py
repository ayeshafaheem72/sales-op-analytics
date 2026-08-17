"""
Generates a synthetic B2B SaaS CRM opportunity dataset for the sales-ops
analytics portfolio project.

Deterministic (fixed seed) so the dataset is reproducible from scratch.
Writes RAW, untouched data to data/opportunities.csv, including the
seeded data-quality quirks. No cleaning happens here or anywhere before
analysis time -- that's the analyst's job in SQL.

Run:
    python scripts/generate_data.py
"""

import csv
import random
from datetime import date, timedelta

SEED = 42
N_OPPS = 5000
OUTPUT_PATH = "data/opportunities.csv"

random.seed(SEED)

TEAMS = {
    "East": ["Dana Whitfield", "Marcus Ibe", "Priya Nandakumar", "Colton Reyes", "Sofia Marchetti"],
    "West": ["Jordan Kessler", "Lena Ostrowski", "Trevor Nakashima", "Alicia Ferreira", "Sam Okafor"],
    "Central": ["Grace Lindqvist", "Miguel Santoro", "Devon Pruitt", "Hannah Voss", "Ray Callahan"],
}

# Seeded quirk: one underperforming rep (normal volume, much lower win rate)
UNDERPERFORMER = "Devon Pruitt"

SEGMENTS = ["SMB", "Mid-Market", "Enterprise", "Strategic"]
SEGMENT_WEIGHTS = [0.40, 0.30, 0.20, 0.10]

# Seeded quirk: Enterprise segment has a materially longer sales cycle
# than the 20-120 day baseline for every other segment.
LONG_CYCLE_SEGMENT = "Enterprise"

SEGMENT_AMOUNT_RANGES = {
    "SMB": (5_000, 25_000),
    "Mid-Market": (20_000, 80_000),
    "Enterprise": (75_000, 300_000),
    "Strategic": (150_000, 750_000),
}

PRODUCTS = ["Core Platform", "Analytics Add-on", "Integration Suite", "Premium Support"]
PRODUCT_WEIGHTS = [0.45, 0.25, 0.20, 0.10]

# Seeded quirk: Integration Suite converts far worse than the other products.
LOW_WIN_PRODUCT = "Integration Suite"

OPEN_STAGES = ["Prospecting", "Qualification", "Needs Analysis", "Proposal", "Negotiation"]
OPEN_STAGE_WEIGHTS = [0.35, 0.25, 0.20, 0.12, 0.08]

BASE_WIN_RATE = 0.23
UNDERPERFORMER_WIN_RATE = 0.09
LOW_WIN_PRODUCT_RATE = 0.11

CLOSED_SHARE = 0.65  # fraction of opportunities that are already closed (won/lost)

DATASET_START = date(2025, 3, 1)
DATASET_END = date(2026, 8, 17)  # "today" for this project

ACCOUNT_PREFIXES = [
    "Brightline", "Northwind", "Cascade", "Ironclad", "Solstice", "Vantage", "Meridian",
    "Pinnacle", "Harborview", "Fieldstone", "Quantum", "Redwood", "Lumen", "Anchor",
    "Crestline", "Fathom", "Granite", "Horizon", "Juniper", "Kestrel", "Lattice",
    "Marrow", "Nimbus", "Outland", "Pathwise", "Ridgeline", "Silverton", "Tidewater",
    "Underline", "Vellum", "Westbrook", "Yardstick", "Zenith", "Alderwood", "Bellcrest",
]
ACCOUNT_SUFFIXES = ["Inc.", "LLC", "Corp.", "Group", "Systems", "Technologies", "Partners", "Holdings"]


def random_date(start: date, end: date) -> date:
    span = (end - start).days
    return start + timedelta(days=random.randint(0, span))


def build_rep_lookup():
    lookup = []
    for team, reps in TEAMS.items():
        for rep in reps:
            lookup.append((rep, team))
    return lookup


def weighted_choice(options, weights):
    return random.choices(options, weights=weights, k=1)[0]


def make_account_name() -> str:
    # Accounts can legitimately have multiple opportunities, so names are
    # not forced unique -- repeats are realistic, not a bug.
    return f"{random.choice(ACCOUNT_PREFIXES)} {random.choice(ACCOUNT_SUFFIXES)}"


def generate_rows():
    rep_lookup = build_rep_lookup()
    rows = []

    for i in range(1, N_OPPS + 1):
        opp_id = f"OPP-{i:05d}"
        rep, team = random.choice(rep_lookup)
        segment = weighted_choice(SEGMENTS, SEGMENT_WEIGHTS)
        product = weighted_choice(PRODUCTS, PRODUCT_WEIGHTS)
        account = make_account_name()

        created_date = random_date(DATASET_START, DATASET_END)

        is_closed = random.random() < CLOSED_SHARE
        # can't have closed in the future / before it had time to move
        days_available = (DATASET_END - created_date).days

        if is_closed and days_available >= 20:
            if segment == LONG_CYCLE_SEGMENT:
                cycle_days = random.randint(90, 180)
            else:
                cycle_days = random.randint(20, 120)
            cycle_days = min(cycle_days, days_available)
            close_date = created_date + timedelta(days=cycle_days)

            win_prob = BASE_WIN_RATE
            if rep == UNDERPERFORMER:
                win_prob = UNDERPERFORMER_WIN_RATE
            if product == LOW_WIN_PRODUCT:
                win_prob = min(win_prob, LOW_WIN_PRODUCT_RATE)

            outcome = "Won" if random.random() < win_prob else "Lost"
            stage = "Closed"
        else:
            close_date = None
            outcome = "Open"
            stage = weighted_choice(OPEN_STAGES, OPEN_STAGE_WEIGHTS)

        lo, hi = SEGMENT_AMOUNT_RANGES[segment]
        amount = round(random.uniform(lo, hi), 2)

        rows.append({
            "opportunity_id": opp_id,
            "account_name": account,
            "sales_rep": rep,
            "team": team,
            "segment": segment,
            "product": product,
            "stage": stage,
            "outcome": outcome,
            "created_date": created_date.isoformat(),
            "close_date": close_date.isoformat() if close_date else "",
            "amount": amount,
        })

    return rows


def apply_dirty_quirks(rows, dirty_fraction=0.03):
    """Mutates ~3% of rows in place with realistic data-entry problems,
    and appends a handful of literal duplicate-ID rows on top."""
    n_dirty = int(len(rows) * dirty_fraction)
    dirty_indices = random.sample(range(len(rows)), n_dirty)

    stage_variants = {
        "Prospecting": ["prospecting", "PROSPECTING", "Prospecting "],
        "Qualification": ["qualification", "Qual", "QUALIFICATION"],
        "Needs Analysis": ["needs analysis", "Needs-Analysis", "NEEDS ANALYSIS"],
        "Proposal": ["proposal", "PROPOSAL", " Proposal"],
        "Negotiation": ["negotiation", "NEGOTIATION", "Negotiaton"],
        "Closed": ["closed", "CLOSED", "Closed "],
    }

    corruption_types = ["null_amount", "null_rep", "negative_amount", "bad_stage_label"]
    duplicates = []

    for idx in dirty_indices:
        row = rows[idx]
        corruption = random.choice(corruption_types)

        if corruption == "null_amount":
            row["amount"] = ""
        elif corruption == "null_rep":
            row["sales_rep"] = ""
        elif corruption == "negative_amount":
            try:
                row["amount"] = round(-abs(float(row["amount"])), 2)
            except ValueError:
                row["amount"] = -1000.0
        elif corruption == "bad_stage_label":
            variants = stage_variants.get(row["stage"])
            if variants:
                row["stage"] = random.choice(variants)

        # Small chance this same dirty row's ID also gets duplicated later
        if random.random() < 0.3:
            duplicates.append(dict(row))

    # A handful of pure duplicate IDs (clean data otherwise) on top of the
    # duplicates spun off from already-dirty rows above.
    extra_dup_count = max(0, int(len(rows) * 0.006) - len(duplicates))
    extra_dup_sources = random.sample(range(len(rows)), extra_dup_count)
    for idx in extra_dup_sources:
        duplicates.append(dict(rows[idx]))

    rows.extend(duplicates)
    random.shuffle(rows)
    return rows


def main():
    rows = generate_rows()
    rows = apply_dirty_quirks(rows)

    fieldnames = [
        "opportunity_id", "account_name", "sales_rep", "team", "segment",
        "product", "stage", "outcome", "created_date", "close_date", "amount",
    ]

    with open(OUTPUT_PATH, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)

    print(f"Wrote {len(rows)} rows (including seeded duplicates) to {OUTPUT_PATH}")


if __name__ == "__main__":
    main()
