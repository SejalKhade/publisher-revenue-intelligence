-- RPM Trends Mart
-- Daily RPM with rolling windows, MoM change, anomaly z-score flag.
-- Powers the RPM Trends page and anomaly alert table in Looker Studio.

with daily_rpm as (
    select
        ae.event_date,
        dd.ad_season,
        dd.is_weekend,
        dd.quarter_label,
        ae.publisher_id,
        ae.channel,
        ae.rpm,
        ae.fill_rate,
        ae.impressions
    from {{ ref('stg_ad_events') }} ae
    join {{ ref('dim_date') }} dd on ae.event_date = dd.calendar_date
),

with_windows as (
    select
        *,
        -- Smoothed RPM signals
        avg(rpm) over (
            partition by publisher_id, channel
            order by event_date
            rows between 6 preceding and current row
        )                                                               as rpm_7d_rolling,

        avg(rpm) over (
            partition by publisher_id, channel
            order by event_date
            rows between 29 preceding and current row
        )                                                               as rpm_30d_rolling,

        -- Standard deviation for z-score anomaly detection
        stddev(rpm) over (
            partition by publisher_id, channel
            order by event_date
            rows between 29 preceding and current row
        )                                                               as rpm_30d_std,

        -- MoM comparison (~30 days ago)
        lag(rpm, 30) over (
            partition by publisher_id, channel order by event_date
        )                                                               as rpm_mom_prior,

        -- Seasonally-adjusted blended RPM (portfolio level, same season)
        avg(rpm) over (
            partition by channel, ad_season
        )                                                               as seasonal_channel_avg_rpm
    from daily_rpm
),

with_anomalies as (
    select
        *,
        -- Z-score: how many std devs from 30d rolling mean
        safe_divide(rpm - rpm_30d_rolling, rpm_30d_std)                 as rpm_zscore,

        -- MoM change
        safe_divide(rpm - rpm_mom_prior, rpm_mom_prior)                 as rpm_mom_pct
    from with_windows
)

select
    event_date,
    publisher_id,
    channel,
    ad_season,
    is_weekend,
    quarter_label,

    round(rpm, 2)                                                       as rpm,
    round(rpm_7d_rolling, 2)                                            as rpm_7d_rolling,
    round(rpm_30d_rolling, 2)                                           as rpm_30d_rolling,
    round(rpm_mom_pct * 100, 1)                                         as rpm_mom_pct,
    round(rpm_zscore, 2)                                                as rpm_zscore,
    round(fill_rate * 100, 1)                                           as fill_rate_pct,
    impressions,

    -- Anomaly classification
    case
        when abs(rpm_zscore) > 2.5  then 'anomaly_severe'
        when abs(rpm_zscore) > 1.5  then 'anomaly_moderate'
        else 'normal'
    end                                                                 as rpm_anomaly_flag,

    -- Seasonal index vs. channel average for that season
    round(safe_divide(rpm, seasonal_channel_avg_rpm), 2)                as seasonal_rpm_index
from with_anomalies
