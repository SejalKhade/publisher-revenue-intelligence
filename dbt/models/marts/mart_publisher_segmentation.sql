{{ config(partition_by=none) }}

-- Publisher Segmentation Mart
-- Publisher-grain snapshot: revenue quartile, 30-day trend, churn risk, and
-- recommended partner action. Powers the Publisher Health page in Looker Studio
-- and the weekly at-risk publisher report for Partner Managers.

with pub_metrics as (
    select
        ae.publisher_id,
        avg(ae.fill_rate)                                               as avg_fill_rate,
        avg(ae.rpm)                                                     as avg_rpm,
        avg(ae.viewability_rate)                                        as avg_viewability,
        sum(ae.revenue)                                                 as total_revenue,
        sum(ae.impressions)                                             as total_impressions,
        min(ae.event_date)                                              as first_active_date,
        max(ae.event_date)                                              as last_active_date,
        count(distinct ae.event_date)                                   as active_days,
        count(distinct ae.channel)                                      as active_channels,

        -- Trailing 30d vs prior 30d (trend signal)
        sum(case when ae.event_date >= date_sub(current_date(), interval 30 day)
                 then ae.revenue else 0 end)                            as rev_last_30d,
        sum(case when ae.event_date between
                      date_sub(current_date(), interval 60 day)
                  and date_sub(current_date(), interval 31 day)
                 then ae.revenue else 0 end)                            as rev_prior_30d
    from {{ ref('stg_ad_events') }} ae
    group by ae.publisher_id
),

with_segments as (
    select
        pm.*,
        p.publisher_name,
        p.tier,
        p.tier_rank,
        p.vertical,
        p.country_hq,
        p.signup_date,

        -- Revenue quartile (Q4 = top earner in portfolio)
        ntile(4) over (order by pm.total_revenue)                       as revenue_quartile,

        -- Revenue trend: positive = growing, negative = declining
        safe_divide(pm.rev_last_30d - pm.rev_prior_30d, pm.rev_prior_30d)
                                                                        as revenue_30d_trend,

        -- Blended RPM across all channels for this publisher
        safe_divide(pm.total_revenue, pm.total_impressions) * 1000      as blended_rpm
    from pub_metrics pm
    join {{ ref('dim_publisher') }} p using (publisher_id)
)

select
    publisher_id,
    publisher_name,
    tier,
    tier_rank,
    vertical,
    country_hq,
    first_active_date,
    last_active_date,
    active_days,
    active_channels,
    revenue_quartile,

    -- Core KPIs
    round(avg_rpm, 2)                                                   as avg_rpm,
    round(blended_rpm, 2)                                               as blended_rpm,
    round(avg_fill_rate * 100, 1)                                       as avg_fill_rate_pct,
    round(avg_viewability * 100, 1)                                     as avg_viewability_pct,
    round(total_revenue, 0)                                             as total_revenue,
    round(rev_last_30d, 0)                                              as rev_last_30d,
    round(revenue_30d_trend * 100, 1)                                   as revenue_trend_30d_pct,

    -- Churn risk: combines revenue decline and fill rate health
    case
        when revenue_30d_trend < -0.20 and avg_fill_rate < 0.80        then 'HIGH'
        when revenue_30d_trend < -0.10 or avg_fill_rate < 0.82         then 'MEDIUM'
        else 'LOW'
    end                                                                 as churn_risk,

    -- Partner action: surfaces the single highest-priority recommendation
    -- for the Publisher Partner Manager's weekly review
    case
        when revenue_30d_trend > 0.15 and avg_fill_rate > 0.90         then 'SCALE — email upsell'
        when avg_rpm > 8.0 and avg_fill_rate < 0.85                    then 'FILL_RATE_OPP — header bidding audit'
        when avg_fill_rate > 0.90 and avg_rpm < 4.0                    then 'RPM_OPP — increase floor price'
        when active_channels < 2                                        then 'DIVERSIFY — add video or native'
        when revenue_30d_trend < -0.20                                  then 'AT_RISK — account health call'
        else 'MAINTAIN'
    end                                                                 as recommended_action,

    -- Days since last active (recency signal)
    date_diff(current_date(), last_active_date, day)                    as days_since_active
from with_segments
order by total_revenue desc
