-- ============================================================
-- BigQuery Table Setup — Publisher Revenue Intelligence
-- Run once after creating your dataset.
-- Replace `your_project.publisher_data` with your project/dataset.
-- ============================================================

-- 1. Publishers dimension
CREATE OR REPLACE TABLE `your_project.publisher_data.publishers` (
  publisher_id   STRING    NOT NULL,
  publisher_name STRING,
  tier           STRING,
  vertical       STRING,
  country_hq     STRING,
  signup_date    DATE,
  is_active      INT64
)
OPTIONS (description = 'Publisher reference dimension — 50 publishers across 5 monetization tiers');

-- 2. Daily ad events (main fact table)
CREATE OR REPLACE TABLE `your_project.publisher_data.ad_events` (
  date             DATE     NOT NULL,
  publisher_id     STRING   NOT NULL,
  channel          STRING   NOT NULL,  -- display | video | native | mobile_app
  ad_requests      INT64,
  impressions      INT64,
  revenue          NUMERIC,
  fill_rate        FLOAT64,
  viewability_rate FLOAT64,
  ctr              FLOAT64,
  ecpm             NUMERIC,
  rpm              NUMERIC
)
PARTITION BY date
CLUSTER BY publisher_id, channel
OPTIONS (description = 'Daily ad performance: publisher × channel grain, 2023-2024');

-- 3. Monthly geo performance
CREATE OR REPLACE TABLE `your_project.publisher_data.geo_performance` (
  month        STRING   NOT NULL,  -- YYYY-MM
  publisher_id STRING   NOT NULL,
  country      STRING   NOT NULL,
  impressions  INT64,
  revenue      NUMERIC,
  rpm          NUMERIC
)
OPTIONS (description = 'Monthly publisher revenue by country');


-- ============================================================
-- Load CSVs via bq CLI (run from your terminal):
-- ============================================================
-- bq load --source_format=CSV --skip_leading_rows=1 \
--   your_project:publisher_data.publishers \
--   data/sample_data/publishers.csv
--
-- bq load --source_format=CSV --skip_leading_rows=1 \
--   --time_partitioning_field=date \
--   your_project:publisher_data.ad_events \
--   data/sample_data/ad_events.csv
--
-- bq load --source_format=CSV --skip_leading_rows=1 \
--   your_project:publisher_data.geo_performance \
--   data/sample_data/geo_performance.csv
