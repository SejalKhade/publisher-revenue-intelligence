# Looker Studio Setup Guide

Connect BigQuery → build the 4-page Publisher Intelligence dashboard.

---

## Prerequisites

- Google Cloud project with BigQuery dataset `publisher_data_dbt` populated by dbt
- Google account with Looker Studio access (free at lookerstudio.google.com)

---

## Step 1 — Create the Report and Connect Data

1. Go to [lookerstudio.google.com](https://lookerstudio.google.com) → **Create → Report**
2. Add a data source: **BigQuery**
3. Connect all three mart tables (add as separate data sources):
   - `your_project.publisher_data_dbt.mart_publisher_performance`
   - `your_project.publisher_data_dbt.mart_channel_attribution`
   - `your_project.publisher_data_dbt.mart_rpm_trends`
4. Name the report: **Publisher Revenue Intelligence**

---

## Page 1 — Executive Summary

**Purpose:** One-screen overview of portfolio health for stakeholder review.

| Component | Type | Data Source | Config |
|-----------|------|------------|--------|
| Total Revenue | Scorecard | publisher_performance | SUM(revenue), compare to prior period |
| Avg RPM | Scorecard | publisher_performance | AVG(blended_rpm) |
| Avg Fill Rate | Scorecard | publisher_performance | AVG(fill_rate_pct) |
| Active Publishers | Scorecard | publisher_performance | COUNT DISTINCT publisher_id |
| Daily Revenue Trend | Time series | publisher_performance | Dimension: event_date · Metric: SUM(revenue) + SUM(rolling_7d_revenue) |
| Quarterly Revenue by Channel | Stacked bar | channel_attribution | Breakdown dim: channel · Metric: SUM(revenue) |
| Top 10 Publishers | Table | publisher_performance | Rows: publisher_name, tier · Metrics: SUM(revenue), AVG(blended_rpm), AVG(fill_rate_pct) · Sort: revenue DESC |

**Date range control:** Add a date range filter control connected to `event_date` on `publisher_performance`.

---

## Page 2 — Publisher Health & Segmentation

**Purpose:** Surface publishers at churn risk and those ready to scale.

| Component | Type | Data Source | Config |
|-----------|------|------------|--------|
| Publisher Leaderboard | Table | publisher_performance | Columns: publisher_name, tier, revenue, blended_rpm, fill_rate_pct, revenue_wow_pct, fill_rate_status · Conditional formatting: fill_rate_status (red=alert, yellow=watch, green=healthy) |
| RPM by Tier | Bar chart | publisher_performance | Dimension: tier · Metric: AVG(blended_rpm) · Sort by RPM DESC |
| Fill Rate Distribution | Scatter | publisher_performance | X: AVG(fill_rate_pct) · Y: AVG(blended_rpm) · Bubble: SUM(revenue) · Color: tier |
| Revenue WoW Trend | Scorecard with sparkline | publisher_performance | Metric: AVG(revenue_wow_pct) · Style: show trend arrow |

**Filter:** Add dropdown filter for `tier` and `fill_rate_status`.

---

## Page 3 — Channel Attribution

**Purpose:** Show which channels drive the most revenue and where the RPM opportunity lies.

| Component | Type | Data Source | Config |
|-----------|------|------------|--------|
| Revenue by Channel | Donut chart | channel_attribution | Dimension: channel · Metric: SUM(revenue) |
| RPM Index by Channel | Bar chart | channel_attribution | Dimension: channel · Metric: AVG(rpm_index) · Reference line at 1.0 |
| Impression Share vs Revenue Share | Combo chart | channel_attribution | Bars: impression_share_pct · Line: revenue_share_pct · Dimension: channel (shows video under-indexing) |
| Fill-Rate Efficiency | Table | channel_attribution | Columns: channel, avg_rpm, avg_fill_rate_pct, rpm_per_fill_efficiency, avg_viewability_pct · Sort: rpm_per_fill_efficiency DESC |
| YoY Revenue Growth | Scorecard per channel | channel_attribution | Filter by channel → metric: revenue_yoy_pct |

**Key story to highlight:** Video has 2.7× the RPM of display but only 15% impression share → largest untapped revenue opportunity in the portfolio.

---

## Page 4 — RPM Trends & Anomaly Detection

**Purpose:** Time-series RPM analysis with anomaly flags for proactive investigation.

| Component | Type | Data Source | Config |
|-----------|------|------------|--------|
| RPM Trend (7d + 30d) | Time series | rpm_trends | Dimension: event_date · Metrics: rpm, rpm_7d_rolling, rpm_30d_rolling |
| Seasonality Index | Bar chart | rpm_trends | Dimension: ad_season · Metric: AVG(seasonal_rpm_index) · Sort: seasonal_rpm_index DESC |
| MoM RPM Change | Scorecard | rpm_trends | Metric: AVG(rpm_mom_pct) |
| Anomaly Alert Table | Table | rpm_trends | Filter: rpm_anomaly_flag != 'normal' · Columns: event_date, publisher_id, channel, rpm, rpm_30d_rolling, rpm_zscore, rpm_anomaly_flag · Conditional formatting: anomaly_severe = red |
| Weekend vs Weekday RPM | Bar chart | rpm_trends | Dimension: is_weekend · Metric: AVG(rpm) |

**Annotation:** Add a text box explaining seasonality: *"Q4 RPM averages 44.9% above Q1 as advertiser budgets peak in October–December."*

---

## Styling Tips

- **Color palette:** Use Google's brand blue (#4285F4) for primary metrics, with secondary orange (#EA4335) for alerts and green (#34A853) for healthy status.
- **Font:** Use Google Sans or Roboto for consistency with Google's internal dashboards.
- **Page theme:** Set background to white (#FFFFFF) with light gray section dividers.
- **Logo:** Add a simple "Publisher Intelligence" text header in the top-left of each page.

---

## Audience Guide — Who Uses Which Page

Different stakeholders need different views. Set up page-level descriptions accordingly:

| Page | Primary audience | Key question it answers |
|------|-----------------|------------------------|
| Page 1 — Executive Summary | Finance, VP/Director, weekly business review | How is the portfolio performing vs. last period? |
| Page 2 — Publisher Health | Publisher Partner Manager | Which of my accounts need a call this week? |
| Page 3 — Channel Attribution | Publisher Development / Marketing | Which channels should we push publishers toward? |
| Page 4 — RPM Trends & Anomaly | Data/Analytics, Operations | Is anything breaking or spiking right now? |

Add this note to the report's description field (File → Report settings → Description) so anyone opening the dashboard knows where to start.

---

## Dashboard URL

After publishing, share the link in your GitHub README as the **Live Demo** link.
