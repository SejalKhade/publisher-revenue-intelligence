-- ============================================================
-- 06 — Portfolio Executive Summary
-- One-row-per-tier snapshot for stakeholder reporting.
-- Designed for a weekly exec review: revenue trend, fill health,
-- top opportunity, and risk flags — all in a single query result.
-- ============================================================

with portfolio_metrics as (
    select
        p.tier,
        count(distinct ae.publisher_id)                             as publisher_count,
        sum(ae.revenue)                                             as total_revenue,
        avg(ae.rpm)                                                 as avg_rpm,
        avg(ae.fill_rate)                                           as avg_fill_rate,
        avg(ae.viewability_rate)                                    as avg_viewability,
        sum(ae.impressions)                                         as total_impressions,
        sum(ae.ad_requests)                                         as total_ad_requests,

        -- Trailing 30d vs prior 30d revenue trend
        sum(case when ae.date >= date_sub(current_date(), interval 30 day)
                 then ae.revenue else 0 end)                        as rev_last_30d,
        sum(case when ae.date between
                      date_sub(current_date(), interval 60 day)
                  and date_sub(current_date(), interval 31 day)
                 then ae.revenue else 0 end)                        as rev_prior_30d,

        -- Publishers below fill threshold (at risk)
        countif(ae.fill_rate < 0.80)                                as low_fill_publisher_days,
        count(*)                                                    as total_publisher_days
    from `your_project.publisher_data.ad_events` ae
    join `your_project.publisher_data.publishers` p using (publisher_id)
    group by p.tier
),

channel_rpm as (
    -- Best-performing channel per tier (opportunity signal)
    select
        p.tier,
        ae.channel,
        avg(ae.rpm)                                                 as channel_rpm,
        row_number() over (
            partition by p.tier
            order by avg(ae.rpm) desc
        )                                                           as rpm_rank
    from `your_project.publisher_data.ad_events` ae
    join `your_project.publisher_data.publishers` p using (publisher_id)
    group by p.tier, ae.channel
),

portfolio_total as (
    select
        sum(total_revenue)      as grand_total_revenue,
        sum(total_impressions)  as grand_total_impressions,
        avg(avg_rpm)            as portfolio_avg_rpm,
        avg(avg_fill_rate)      as portfolio_avg_fill_rate
    from portfolio_metrics
)

select
    pm.tier,
    pm.publisher_count,

    -- Revenue
    round(pm.total_revenue, 0)                                      as total_revenue,
    round(safe_divide(pm.total_revenue, pt.grand_total_revenue) * 100, 1)
                                                                    as revenue_share_pct,
    round(safe_divide(pm.rev_last_30d - pm.rev_prior_30d, pm.rev_prior_30d) * 100, 1)
                                                                    as revenue_trend_30d_pct,

    -- Efficiency
    round(pm.avg_rpm, 2)                                            as avg_rpm,
    round(pm.avg_rpm - pt.portfolio_avg_rpm, 2)                     as rpm_vs_portfolio,
    round(pm.avg_fill_rate * 100, 1)                                as avg_fill_rate_pct,

    -- At-risk signal
    round(safe_divide(pm.low_fill_publisher_days, pm.total_publisher_days) * 100, 1)
                                                                    as pct_days_below_fill_threshold,

    -- Top channel opportunity for this tier
    cr.channel                                                      as top_rpm_channel,
    round(cr.channel_rpm, 2)                                        as top_channel_rpm,

    -- Executive health flag
    case
        when safe_divide(pm.rev_last_30d - pm.rev_prior_30d, pm.rev_prior_30d) < -0.15
             and pm.avg_fill_rate < 0.80                            then '🔴 AT RISK'
        when safe_divide(pm.rev_last_30d - pm.rev_prior_30d, pm.rev_prior_30d) < -0.08
             or pm.avg_fill_rate < 0.82                             then '🟡 WATCH'
        when safe_divide(pm.rev_last_30d - pm.rev_prior_30d, pm.rev_prior_30d) > 0.10
             and pm.avg_fill_rate > 0.88                            then '🟢 SCALE'
        else '⚪ STABLE'
    end                                                             as portfolio_health_flag

from portfolio_metrics pm
cross join portfolio_total pt
join channel_rpm cr on cr.tier = pm.tier and cr.rpm_rank = 1
order by pm.total_revenue desc;
