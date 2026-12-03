-- ============================================================
-- 02 — Fill Rate Diagnostic
-- Identifies publishers and channels with significant fill rate drops,
-- quantifies the revenue impact, and prioritizes investigations.
-- ============================================================

with baseline as (
    -- Prior 30-60 day performance baseline
    select
        publisher_id,
        channel,
        avg(fill_rate)   as baseline_fill_rate,
        avg(rpm)         as baseline_rpm,
        sum(impressions) as baseline_impressions
    from `your_project.publisher_data.ad_events`
    where date between date_sub(current_date(), interval 60 day)
                   and date_sub(current_date(), interval 31 day)
    group by 1, 2
),

current_period as (
    -- Most recent 30 days
    select
        publisher_id,
        channel,
        avg(fill_rate)   as current_fill_rate,
        avg(rpm)         as current_rpm,
        sum(impressions) as current_impressions,
        sum(revenue)     as current_revenue
    from `your_project.publisher_data.ad_events`
    where date >= date_sub(current_date(), interval 30 day)
    group by 1, 2
),

fill_rate_issues as (
    select
        c.publisher_id,
        p.tier,
        p.vertical,
        c.channel,
        round(b.baseline_fill_rate * 100, 1)                    as baseline_fill_pct,
        round(c.current_fill_rate * 100, 1)                     as current_fill_pct,
        round((c.current_fill_rate - b.baseline_fill_rate) * 100, 2) as fill_rate_delta_pp,

        -- Estimated revenue lost due to fill rate decline
        -- Lost impressions × current RPM / 1000
        round(
            (b.baseline_fill_rate - c.current_fill_rate)
            / b.baseline_fill_rate
            * c.current_impressions
            * c.current_rpm / 1000,
            0
        )                                                        as estimated_lost_revenue_30d,

        c.current_revenue,
        c.current_impressions
    from current_period c
    join baseline b using (publisher_id, channel)
    join `your_project.publisher_data.publishers` p using (publisher_id)
    where c.current_fill_rate < b.baseline_fill_rate * 0.95  -- flag only 5%+ drops
)

select
    publisher_id,
    tier,
    vertical,
    channel,
    baseline_fill_pct,
    current_fill_pct,
    fill_rate_delta_pp,
    estimated_lost_revenue_30d,
    current_revenue,
    -- Investigation priority rank by revenue impact
    row_number() over (order by estimated_lost_revenue_30d desc) as investigation_priority,
    -- Severity classification
    case
        when fill_rate_delta_pp < -10 then 'CRITICAL'
        when fill_rate_delta_pp < -5  then 'HIGH'
        else 'MEDIUM'
    end as severity
from fill_rate_issues
order by estimated_lost_revenue_30d desc
limit 50;
