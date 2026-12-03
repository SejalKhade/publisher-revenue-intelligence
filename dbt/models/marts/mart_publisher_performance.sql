-- Publisher Performance Mart
-- Daily grain: publisher × date with rolling windows, WoW trend, and alert flags.
-- Powers the Publisher Leaderboard and Health pages in Looker Studio.

with daily as (
    select
        ae.event_date,
        ae.publisher_id,
        p.publisher_name,
        p.tier,
        p.tier_rank,
        p.vertical,
        p.country_hq,

        sum(ae.impressions)                                             as impressions,
        sum(ae.ad_requests)                                             as ad_requests,
        sum(ae.revenue)                                                 as revenue,
        avg(ae.fill_rate)                                               as avg_fill_rate,
        avg(ae.viewability_rate)                                        as avg_viewability,
        safe_divide(sum(ae.revenue), sum(ae.impressions)) * 1000        as blended_rpm,
        sum(ae.unfilled_requests)                                       as unfilled_requests
    from {{ ref('stg_ad_events') }} ae
    join {{ ref('dim_publisher') }} p using (publisher_id)
    group by 1, 2, 3, 4, 5, 6, 7
),

with_windows as (
    select
        *,
        -- 7-day rolling revenue (smooths weekly patterns)
        avg(revenue) over (
            partition by publisher_id
            order by event_date
            rows between 6 preceding and current row
        )                                                               as rolling_7d_revenue,

        -- 30-day rolling RPM (baseline trend reference)
        avg(blended_rpm) over (
            partition by publisher_id
            order by event_date
            rows between 29 preceding and current row
        )                                                               as rolling_30d_rpm,

        -- 7-day fill rate average (for anomaly detection)
        avg(avg_fill_rate) over (
            partition by publisher_id
            order by event_date
            rows between 6 preceding and current row
        )                                                               as rolling_7d_fill_rate,

        -- WoW revenue comparison (7 days ago)
        lag(revenue, 7) over (
            partition by publisher_id order by event_date
        )                                                               as revenue_wow_prior,

        -- Cumulative revenue (for running total chart)
        sum(revenue) over (
            partition by publisher_id
            order by event_date
            rows between unbounded preceding and current row
        )                                                               as cumulative_revenue
    from daily
)

select
    event_date,
    publisher_id,
    publisher_name,
    tier,
    tier_rank,
    vertical,
    country_hq,

    impressions,
    ad_requests,
    unfilled_requests,
    round(revenue, 2)                                                   as revenue,
    round(avg_fill_rate * 100, 2)                                       as fill_rate_pct,
    round(avg_viewability * 100, 2)                                     as viewability_pct,
    round(blended_rpm, 2)                                               as blended_rpm,
    round(rolling_7d_revenue, 2)                                        as rolling_7d_revenue,
    round(rolling_30d_rpm, 2)                                           as rolling_30d_rpm,
    round(cumulative_revenue, 2)                                        as cumulative_revenue,

    -- WoW revenue change
    round(
        safe_divide(revenue - revenue_wow_prior, revenue_wow_prior) * 100, 1
    )                                                                   as revenue_wow_pct,

    -- Fill rate health flag
    case
        when avg_fill_rate < rolling_7d_fill_rate * 0.90               then 'fill_rate_alert'
        when avg_fill_rate < rolling_7d_fill_rate * 0.95               then 'fill_rate_watch'
        else 'healthy'
    end                                                                 as fill_rate_status,

    -- RPM anomaly (> 1.5 std dev from 30d rolling; approximated by 20% threshold)
    case
        when blended_rpm > rolling_30d_rpm * 1.20                      then 'rpm_spike'
        when blended_rpm < rolling_30d_rpm * 0.80                      then 'rpm_dip'
        else 'normal'
    end                                                                 as rpm_status
from with_windows
