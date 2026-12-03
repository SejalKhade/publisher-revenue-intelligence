-- Channel Attribution Mart
-- Daily channel-level performance with revenue share, efficiency metrics,
-- and YoY comparisons. Powers the Channel Mix page in Looker Studio.

with channel_daily as (
    select
        ae.event_date,
        ae.channel,
        dc.display_name                                                 as channel_display_name,
        dc.format_category,
        dc.typical_rpm_low,
        dc.typical_rpm_high,

        sum(ae.impressions)                                             as impressions,
        sum(ae.ad_requests)                                             as ad_requests,
        sum(ae.revenue)                                                 as revenue,
        avg(ae.rpm)                                                     as avg_rpm,
        avg(ae.fill_rate)                                               as avg_fill_rate,
        avg(ae.viewability_rate)                                        as avg_viewability,
        count(distinct ae.publisher_id)                                 as active_publishers
    from {{ ref('stg_ad_events') }} ae
    join {{ ref('dim_channel') }} dc using (channel)
    group by 1, 2, 3, 4, 5, 6
),

with_share as (
    select
        *,
        -- Portfolio-level totals for the day
        sum(revenue) over (partition by event_date)                     as portfolio_daily_revenue,
        sum(impressions) over (partition by event_date)                 as portfolio_daily_impressions,

        -- Blended portfolio RPM for the day (benchmark)
        safe_divide(
            sum(revenue) over (partition by event_date),
            sum(impressions) over (partition by event_date)
        ) * 1000                                                        as portfolio_blended_rpm
    from channel_daily
),

with_yoy as (
    select
        *,
        -- YoY revenue (same date prior year)
        lag(revenue, 365) over (partition by channel order by event_date) as revenue_yoy_prior,
        lag(avg_rpm, 365) over (partition by channel order by event_date) as rpm_yoy_prior
    from with_share
)

select
    event_date,
    channel,
    channel_display_name,
    format_category,

    impressions,
    round(revenue, 2)                                                   as revenue,
    round(avg_rpm, 2)                                                   as avg_rpm,
    round(avg_fill_rate * 100, 2)                                       as avg_fill_rate_pct,
    round(avg_viewability * 100, 2)                                     as avg_viewability_pct,
    active_publishers,

    -- Revenue and impression share within day's portfolio
    round(safe_divide(revenue, portfolio_daily_revenue) * 100, 1)       as revenue_share_pct,
    round(safe_divide(impressions, portfolio_daily_impressions) * 100, 1) as impression_share_pct,

    -- RPM index vs. portfolio blended RPM (> 1.0 = above average)
    round(safe_divide(avg_rpm, portfolio_blended_rpm), 2)               as rpm_index,

    -- Efficiency: RPM per percentage point of fill rate
    round(safe_divide(avg_rpm, avg_fill_rate), 2)                       as rpm_per_fill_efficiency,

    -- YoY growth
    round(
        safe_divide(revenue - revenue_yoy_prior, revenue_yoy_prior) * 100, 1
    )                                                                   as revenue_yoy_pct,
    round(
        safe_divide(avg_rpm - rpm_yoy_prior, rpm_yoy_prior) * 100, 1
    )                                                                   as rpm_yoy_pct,

    -- RPM vs. channel benchmark
    case
        when avg_rpm >= typical_rpm_high                               then 'above_benchmark'
        when avg_rpm >= typical_rpm_low                                then 'within_benchmark'
        else 'below_benchmark'
    end                                                                 as rpm_benchmark_status
from with_yoy
