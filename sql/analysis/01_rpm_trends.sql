-- ============================================================
-- 01 — RPM Trend Analysis
-- Rolling averages, YoY comparison, tier breakdown
-- Purpose: Surface revenue optimization opportunities by channel and tier
-- ============================================================

with daily_rpm as (
    select
        date,
        p.tier,
        ae.channel,
        sum(ae.impressions)                                                 as impressions,
        sum(ae.revenue)                                                     as revenue,
        safe_divide(sum(ae.revenue), sum(ae.impressions)) * 1000            as blended_rpm,
        avg(ae.fill_rate)                                                   as avg_fill_rate,
        avg(ae.viewability_rate)                                            as avg_viewability
    from `your_project.publisher_data.ad_events` ae
    join `your_project.publisher_data.publishers` p using (publisher_id)
    group by 1, 2, 3
),

rpm_with_trends as (
    select
        date,
        tier,
        channel,
        blended_rpm,
        avg_fill_rate,
        avg_viewability,

        -- 7-day rolling RPM (smooths day-of-week noise)
        avg(blended_rpm) over (
            partition by tier, channel
            order by date
            rows between 6 preceding and current row
        ) as rpm_7d_rolling,

        -- 30-day rolling RPM (baseline trend signal)
        avg(blended_rpm) over (
            partition by tier, channel
            order by date
            rows between 29 preceding and current row
        ) as rpm_30d_rolling,

        -- YoY comparison
        lag(blended_rpm, 365) over (
            partition by tier, channel
            order by date
        ) as rpm_yoy_prior,

        -- Rank channels within tier by RPM each day
        rank() over (
            partition by date, tier
            order by blended_rpm desc
        ) as channel_rpm_rank_in_tier
    from daily_rpm
)

select
    date,
    tier,
    channel,
    round(blended_rpm, 2)                                                       as blended_rpm,
    round(rpm_7d_rolling, 2)                                                    as rpm_7d_rolling,
    round(rpm_30d_rolling, 2)                                                   as rpm_30d_rolling,
    round(avg_fill_rate * 100, 1)                                               as fill_rate_pct,
    round(avg_viewability * 100, 1)                                             as viewability_pct,
    round(
        safe_divide(blended_rpm - rpm_yoy_prior, rpm_yoy_prior) * 100, 1
    )                                                                           as rpm_yoy_pct_change,
    channel_rpm_rank_in_tier
from rpm_with_trends
where date >= '2023-01-01'
order by tier, channel, date;
