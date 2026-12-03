-- ============================================================
-- 03 — Publisher Segmentation
-- Revenue quartiles, 30-day trend, churn risk, growth actions
-- Surfaces which publishers need intervention vs. which to scale
-- ============================================================

with pub_metrics as (
    select
        publisher_id,
        avg(fill_rate)          as avg_fill_rate,
        avg(rpm)                as avg_rpm,
        avg(viewability_rate)   as avg_viewability,
        sum(revenue)            as total_revenue,
        sum(impressions)        as total_impressions,
        min(date)               as first_active_date,
        max(date)               as last_active_date,
        count(distinct date)    as active_days,

        -- 30-day revenue trend
        sum(case when date >= date_sub(current_date(), interval 30 day)
                 then revenue else 0 end)                       as rev_last_30d,
        sum(case when date between date_sub(current_date(), interval 60 day)
                           and date_sub(current_date(), interval 31 day)
                 then revenue else 0 end)                       as rev_prior_30d,

        -- Channel diversity (more channels = less churn risk)
        count(distinct channel)                                 as active_channels
    from `your_project.publisher_data.ad_events`
    group by publisher_id
),

with_segments as (
    select
        pm.*,
        p.tier,
        p.vertical,
        p.country_hq,

        -- Revenue quartile (Q4 = top earner)
        ntile(4) over (order by total_revenue)                 as revenue_quartile,

        -- Revenue trend
        safe_divide(rev_last_30d - rev_prior_30d, rev_prior_30d) as revenue_30d_trend,

        -- Revenue per impression (efficiency)
        safe_divide(total_revenue, total_impressions) * 1000   as blended_rpm
    from pub_metrics pm
    join `your_project.publisher_data.publishers` p using (publisher_id)
)

select
    publisher_id,
    tier,
    vertical,
    country_hq,
    revenue_quartile,
    active_channels,

    round(avg_rpm, 2)               as avg_rpm,
    round(avg_fill_rate * 100, 1)   as avg_fill_rate_pct,
    round(avg_viewability * 100, 1) as avg_viewability_pct,
    round(total_revenue, 0)         as total_revenue,
    round(rev_last_30d, 0)          as rev_last_30d,
    round(revenue_30d_trend * 100, 1) as revenue_trend_30d_pct,
    active_days,

    -- Churn risk signal
    case
        when revenue_30d_trend < -0.20 and avg_fill_rate < 0.80  then 'HIGH'
        when revenue_30d_trend < -0.10 or avg_fill_rate < 0.82   then 'MEDIUM'
        else 'LOW'
    end as churn_risk,

    -- Recommended growth action for CSM/marketing outreach
    case
        when revenue_30d_trend > 0.15 and avg_fill_rate > 0.90   then 'SCALE — email upsell'
        when avg_rpm > 8.0 and avg_fill_rate < 0.85              then 'FILL_RATE_OPP — optimize header bidding'
        when avg_fill_rate > 0.90 and avg_rpm < 4.0              then 'RPM_OPP — increase floor price'
        when active_channels < 2                                  then 'DIVERSIFY — add video/native'
        when revenue_30d_trend < -0.20                           then 'AT_RISK — account health call'
        else 'MAINTAIN'
    end as recommended_action

from with_segments
order by total_revenue desc;
