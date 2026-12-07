# Publisher Revenue Intelligence

**BigQuery · dbt · Looker Studio · Python**

**[Live Dashboard →](https://datastudio.google.com/reporting/216bc45d-1a48-4ae0-9763-1ddb2a894cad)** (Looker Studio · BigQuery live data · 4 pages)

End-to-end analytics pipeline and dashboard suite for publisher ad monetization — modeled on AdSense/Ad Manager metrics. Surfaces RPM trends, fill-rate gaps, channel attribution, and publisher health signals across a 50-publisher, 2-year dataset.

---

## Key Findings

| Insight | Metric |
|---------|--------|
| Video channel RPM vs. display | **2.7× higher** ($13.98 vs. $5.24) with only 15% impression share — largest revenue gap in portfolio |
| Q4 vs. Q1 RPM seasonality | **+44.9% RPM lift** in Q4 2024 vs. Q1 2024 — matching real advertiser budget cycles |
| Fill-rate opportunity | **24 publishers** (48%) averaging below 80% fill — $45.7M in estimated unfilled revenue |
| Premium tier leverage | 5 premium publishers generate **55% of total portfolio revenue** at $14.20 avg RPM vs. $4.47 for long-tail |

---

## What This Demonstrates

| Google MDA Requirement | Coverage |
|------------------------|----------|
| Marketing channel performance analysis | Channel attribution mart: revenue share, RPM index, fill-rate efficiency by channel |
| Campaign experimentation & incrementality | `05_incrementality.sql` — randomized holdout design for publisher email outreach, identical to consumer email pattern |
| Data pipelines & BI infrastructure | Python generator → BigQuery (partitioned, clustered) → 10 dbt models → Looker Studio |
| Customer / publisher journey analysis | Publisher segmentation: churn risk, growth action, funnel from ad request → filled impression → revenue |
| Data modeling & warehousing | Star schema: 3 dims, 4 fact/mart tables, 48 dbt tests, Snowflake-compatible |
| Stakeholder communication | FINDINGS.md documents how results translate to partner-facing recommendations for Publisher Development, Partner Managers, and Finance — mapped to audience by role |

---

## Tech Stack

```
Python (pandas, numpy)   →  Synthetic data generation (146,200 ad event rows)
BigQuery                 →  Partitioned by date, clustered by publisher + channel
dbt                      →  10 models (staging → dims → marts), 48 data-quality tests
Looker Studio            →  4-page dashboard connected to BigQuery marts
SQL (BigQuery dialect)   →  5 analytical queries: RPM trends, fill diagnostics,
                            publisher segmentation, channel attribution, incrementality
```

---

## Dataset Overview

| Table | Rows | Grain |
|-------|------|-------|
| `publishers` | 50 | Publisher |
| `ad_events` | 146,200 | Publisher × Channel × Day |
| `geo_performance` | 12,000 | Publisher × Country × Month |

**Coverage:** 2023-01-01 → 2024-12-31  
**Channels:** display · video · native · mobile_app  
**Publisher tiers:** premium · mid-market · mobile-first · video-focused · long-tail  
**Geographies:** US · UK · CA · AU · DE · FR · IN · BR · MX · JP

---

## Looker Studio Dashboard (4 Pages)

### Page 1 — Executive Summary
KPI scorecard: Total Revenue, Avg RPM, Avg Fill Rate, Active Publishers  
Revenue trend line (daily, with 7-day rolling average)  
Revenue by channel (stacked bar, quarterly)  
Top 10 publishers by revenue (table)

### Page 2 — Publisher Health & Segmentation
Publisher leaderboard with churn risk badges  
RPM distribution by tier (box plot)  
Fill rate heatmap: publisher × month  
30-day revenue trend vs. prior period (scatter)

### Page 3 — Channel Attribution
Channel revenue mix (donut)  
RPM index by channel vs. blended portfolio (bar, indexed to 1.0)  
Impression share vs. revenue share gap chart (video under-indexed)  
Channel efficiency: RPM per fill-rate point

### Page 4 — RPM Trends & Anomaly Detection
RPM trend with 7-day and 30-day rolling averages (line)  
RPM seasonality index (Q4 lift highlighted)  
Anomaly alert table: publishers flagged with rpm_zscore > 1.5  
MoM RPM change waterfall by channel

---

## Project Structure

```
publisher-revenue-intelligence/
├── data/
│   ├── generate_data.py          # Synthetic publisher data generator
│   └── sample_data/              # Generated CSVs (gitignored)
│
├── sql/
│   ├── setup/create_tables.sql   # BigQuery DDL + load instructions
│   └── analysis/
│       ├── 01_rpm_trends.sql     # Rolling RPM with YoY, tier breakdown
│       ├── 02_fill_rate_diagnostic.sql  # Root-cause: fill drop + revenue impact
│       ├── 03_publisher_segmentation.sql # Churn risk, growth action labels
│       ├── 04_channel_attribution.sql   # Revenue mix, RPM efficiency, YoY
│       └── 05_incrementality.sql        # Holdout test design for publisher outreach
│
├── dbt/
│   ├── dbt_project.yml
│   ├── profiles.yml.example
│   └── models/
│       ├── staging/              # stg_ad_events, stg_publishers (views)
│       ├── dims/                 # dim_publisher, dim_channel, dim_date (tables)
│       └── marts/                # mart_publisher_performance,
│                                 # mart_channel_attribution, mart_rpm_trends
│
└── looker_studio/
    └── SETUP_GUIDE.md            # Step-by-step dashboard build instructions
```


---

## dbt Model Lineage

```mermaid
flowchart LR
    subgraph Sources["📥 Sources (BigQuery)"]
        A[(ad_events\n146,200 rows)]
        B[(publishers\n50 rows)]
    end

    subgraph Staging["🔄 Staging (Views)"]
        C[stg_ad_events]
        D[stg_publishers]
    end

    subgraph Dims["📐 Dimensions (Tables)"]
        E[dim_publisher]
        F[dim_channel]
        G[dim_date]
    end

    subgraph Marts["📊 Marts (Tables)"]
        H[mart_publisher_performance\n36.5k rows]
        I[mart_channel_attribution\n2.9k rows]
        J[mart_rpm_trends\n146k rows]
        K[mart_publisher_segmentation\n50 rows]
    end

    A --> C
    B --> D
    C --> E
    D --> E
    C --> F
    C --> G
    C & E & F & G --> H
    C & F --> I
    C & G --> J
    H --> K
```
---

## Quick Start

### 1. Generate the data
```bash
pip install -r requirements.txt
python data/generate_data.py
# Outputs: data/sample_data/{publishers,ad_events,geo_performance}.csv
```

### 2. Create BigQuery tables and load data
```bash
# Create a GCP project and BigQuery dataset named publisher_data
# Edit sql/setup/create_tables.sql: replace your_project with your project id

bq mk --dataset your_project:publisher_data

bq load --source_format=CSV --skip_leading_rows=1 \
  your_project:publisher_data.publishers \
  data/sample_data/publishers.csv

bq load --source_format=CSV --skip_leading_rows=1 \
  --time_partitioning_field=date \
  your_project:publisher_data.ad_events \
  data/sample_data/ad_events.csv

bq load --source_format=CSV --skip_leading_rows=1 \
  your_project:publisher_data.geo_performance \
  data/sample_data/geo_performance.csv
```

### 3. Run dbt models
```bash
cp dbt/profiles.yml.example ~/.dbt/profiles.yml
# Edit profiles.yml: set your GCP project id

cd dbt
dbt deps
dbt run      # builds 10 models: 2 staging views + 3 dims + 3 marts
dbt test     # runs 48 data-quality tests
```

### 4. Build the Looker Studio dashboard
See `looker_studio/SETUP_GUIDE.md` for the step-by-step chart configuration.  
Connect to your BigQuery project → `publisher_data_dbt` dataset → mart tables.

---

## SQL Highlights

**Rolling RPM with window functions** (`01_rpm_trends.sql`):
```sql
avg(blended_rpm) over (
    partition by tier, channel
    order by date
    rows between 6 preceding and current row
) as rpm_7d_rolling
```

**Unfilled revenue impact** (`02_fill_rate_diagnostic.sql`):
```sql
(baseline_fill_rate - current_fill_rate)
/ baseline_fill_rate
* current_impressions
* current_rpm / 1000  as estimated_lost_revenue_30d
```

**Deterministic holdout assignment** (`05_incrementality.sql`):
```sql
case when mod(abs(farm_fingerprint(publisher_id)), 10) < 7
     then 'TREATMENT' else 'HOLDOUT'
end as test_group
```

---

## Work Authorization
F-1 OPT · M.S. Data Science, UT Arlington (May 2026)
