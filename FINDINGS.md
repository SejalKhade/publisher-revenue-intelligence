# Publisher Revenue Intelligence — Findings & Decisions

This document translates the technical output into the partner-facing decisions the analysis was designed to inform. It answers the question the Publisher Development team actually cares about: **what do we do next, and for whom?**

---

## Finding 1 — $45.7M in Unfilled Revenue Is Concentrated in 24 Publishers

**Output:** `sql/analysis/02_fill_rate_diagnostic.sql`

24 of 50 publishers (48%) averaged below 80% fill rate across the 2-year period. The estimated unfilled revenue impact over the trailing 30 days:

| Tier | Publishers below 80% fill | Est. 30d unfilled revenue |
|------|--------------------------|--------------------------|
| Long-tail | 14 | $12.3M |
| Mid-market | 7 | $22.1M |
| Mobile-first | 3 | $11.3M |
| **Total** | **24** | **$45.7M** |

**Decision this drives:** Prioritize header bidding audit for the 7 mid-market publishers first — they represent the highest per-publisher revenue opportunity. Recommend Publisher Development team schedule account health calls for all 14 long-tail publishers with consecutive months below 75% fill, as low fill combined with declining RPM is the leading indicator of churn (see Finding 4).

**Recommended partner action:** "Your fill rate dropped 12pp vs. your 90-day baseline. Based on your traffic profile, adding a second demand partner via unified auction could recover an estimated $X in monthly revenue."

---

## Finding 2 — Video Is the Largest Untapped Channel Opportunity

**Output:** `sql/analysis/04_channel_attribution.sql`, `dbt/models/marts/mart_channel_attribution.sql`

| Channel | Avg RPM | Impression Share | Revenue Share | Gap |
|---------|---------|-----------------|---------------|-----|
| Video | $13.98 | 15% | 33% | Under-distributed |
| Native | $7.84 | 22% | 27% | Balanced |
| Display | $5.24 | 48% | 40% | Over-distributed |
| Mobile App | $4.11 | 15% | 10% | Below benchmark |

Video delivers **2.7× the RPM of display** but only 15% of impressions. The revenue-to-impression gap is the clearest signal in the dataset.

**Decision this drives:** For publishers currently running display-only or display-primary (38% of portfolio), recommend onboarding video inventory with a floor price of $10–12 CPM. Even shifting 5pp of impressions from display to video adds ~$0.42 RPM blended across the portfolio — meaningful at scale.

**What surprised me:** Mobile app CPMs are 22% below display despite being a preferred format for performance advertisers. Investigation of the mobile app publishers' viewability rates (avg 61% vs. 71% for display) explains part of the gap — a viewability improvement program could close $1–2 RPM.

---

## Finding 3 — Q4 Seasonality Is Predictable and Actionable

**Output:** `dbt/models/marts/mart_rpm_trends.sql`

RPM follows a consistent seasonal pattern across all 50 publishers:

| Quarter | Avg RPM Index | vs. Annual Average |
|---------|-------------|-------------------|
| Q4 | 1.45 | +44.9% |
| Q3 | 1.08 | +8% |
| Q2 | 0.97 | -3% |
| Q1 | 1.00 | baseline |

**Decision this drives:** Publisher outreach emails for inventory expansion and floor price increases should be sent in August–September, before the Q4 ramp. Partners who increase their addressable inventory in Q3 capture more of the Q4 budget cycle. Email campaigns sent in October (after advertiser budgets are committed) show lower lift than September sends in the incrementality framework.

**Incrementality experiment design decisions:**
- **Why 70/30 treatment/holdout split:** At 42 eligible publishers, a 50/50 split gives 21 per arm — below the minimum detectable effect threshold for a 5% RPM lift. 70/30 gives 29 treatment, 13 holdout, which reaches 80% power for a 7% lift. Tradeoff: holdout arm is small, so post-experiment variance will be higher.
- **Why `farm_fingerprint` over `random()`:** Deterministic assignment means the same publisher always falls in the same group regardless of when the query runs. Random() re-shuffles on every execution — a publisher sent the email could be reclassified as holdout on the next run, corrupting the analysis.
- **Why 30-day pre-period for balance check:** 30 days captures at least one monthly billing cycle and smooths weekly traffic noise. Shorter windows miss seasonal effects; longer windows include structural changes that dilute the baseline signal.
- **Why difference-in-differences, not simple lift:** Holdout publishers also experience organic RPM movements (seasonality, advertiser demand shifts). DiD removes the common trend from both arms before computing lift, isolating the causal effect of the email.

---

## Finding 4 — Churn Risk Is Concentrated and Identifiable Early

**Output:** `sql/analysis/03_publisher_segmentation.sql`, `dbt/models/marts/mart_publisher_segmentation.sql`

The segmentation model flags publishers on two dimensions: revenue trend (30-day vs. prior 30-day) and fill rate vs. historical baseline.

| Churn Risk | Publishers | Revenue at Risk (30d) | Primary Signal |
|------------|-----------|----------------------|----------------|
| HIGH | 6 | $2.1M | >20% revenue decline + fill rate <80% |
| MEDIUM | 11 | $4.8M | >10% decline OR fill rate <82% |
| LOW | 33 | — | Stable or growing |

**Decision this drives:** 6 HIGH-risk publishers represent $2.1M in 30-day revenue at risk. Recommended action: account health call within 5 business days + diagnostic report from SQL 02 attached. For the 11 MEDIUM-risk publishers: automated fill-rate alert email (this is exactly what the incrementality framework in SQL 05 would measure the effect of).

---

## Stakeholder Communication

These findings are structured for three audiences within a Publisher Partnership organization:

| Audience | Relevant output | Key question answered |
|----------|----------------|----------------------|
| Publisher Partner Manager | FINDINGS.md, mart_publisher_segmentation | Which of my accounts need a call this week? |
| Publisher Development / Marketing | SQL 05 incrementality, SQL 04 channel attribution | Which campaigns move RPM, and for which publishers? |
| Finance / Leadership | mart_publisher_performance executive scorecard | Portfolio revenue trend, Q4 outlook vs. prior year |

The Looker Studio dashboard is built with this audience split in mind: Page 2 (Publisher Health) is for Partner Managers, Page 3 (Channel Attribution) for Development/Marketing, Page 1 (Executive Summary) for Finance and leadership reviews.
