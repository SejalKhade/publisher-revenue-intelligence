-- ============================================================
-- 04 — Channel Attribution & Revenue Mix
-- Quarterly channel performance, revenue share, efficiency (RPM per fill point),
-- and YoY RPM trends. Answers: which channels drive the most incremental value?
-- ============================================================

with channel_quarterly as (
    select
        extract(year from date)     as year,
        extract(quarter from date)  as quarter,
        channel,
        sum(impressions)            as impressions,
        sum(revenue)                as revenue,
        sum(ad_requests)            as ad_requests,
        avg(rpm)                    as avg_rpm,
        avg(fill_rate)              as avg_fill_rate,
        avg(viewability_rate)       as avg_viewability,
        count(distinct publisher_id) as publisher_count
    from `your_project.publisher_data.ad_events`
    group by 1, 2, 3
),

with_share as (
    select
        *,
        -- Revenue and impression share within quarter
        safe_divide(revenue, sum(revenue) over (partition by year, quarter)) as revenue_share,
        safe_divide(impressions, sum(impressions) over (partition by year, quarter)) as impression_share,

        -- Blended quarterly RPM for the period
        safe_divide(sum(revenue) over (partition by year, quarter),
                    sum(impressions) over (partition by year, quarter)) * 1000  as blended_quarterly_rpm,

        -- RPM efficiency: how much RPM per percentage point of fill rate
        -- High RPM + high fill = most efficient channel
        safe_divide(avg_rpm, avg_fill_rate) as rpm_per_fill_efficiency
    from channel_quarterly
),

with_yoy as (
    select
        *,
        -- YoY RPM growth (compare same channel, same quarter, prior year)
        lag(avg_rpm) over (partition by channel, quarter order by year) as prior_year_rpm,
        lag(revenue) over (partition by channel, quarter order by year) as prior_year_revenue
    from with_share
)

select
    year,
    quarter,
    channel,

    round(impressions / 1e6, 2)                     as impressions_m,
    round(revenue, 0)                               as revenue,
    round(revenue_share * 100, 1)                   as revenue_share_pct,
    round(impression_share * 100, 1)                as impression_share_pct,
    round(avg_rpm, 2)                               as avg_rpm,

    -- RPM index vs. blended average (> 1.0 = above average)
    round(safe_divide(avg_rpm, blended_quarterly_rpm), 2) as rpm_index,

    round(avg_fill_rate * 100, 1)                   as avg_fill_rate_pct,
    round(avg_viewability * 100, 1)                 as avg_viewability_pct,
    round(rpm_per_fill_efficiency, 2)               as rpm_per_fill_efficiency,
    publisher_count,

    -- YoY RPM growth
    round(safe_divide(avg_rpm - prior_year_rpm, prior_year_rpm) * 100, 1) as rpm_yoy_pct,
    round(safe_divide(revenue - prior_year_revenue, prior_year_revenue) * 100, 1) as revenue_yoy_pct

from with_yoy
order by year, quarter, revenue desc;
