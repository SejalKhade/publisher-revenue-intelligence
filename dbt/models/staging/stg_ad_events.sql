-- Staging: clean and type-cast raw ad_events
-- One row per publisher × channel × day

with source as (
    select * from {{ source('raw', 'ad_events') }}
),

cleaned as (
    select
        cast(date as date)                                      as event_date,
        publisher_id,
        lower(trim(channel))                                    as channel,
        cast(ad_requests as int64)                             as ad_requests,
        cast(impressions as int64)                             as impressions,
        cast(revenue as numeric)                               as revenue,
        cast(fill_rate as float64)                             as fill_rate,
        cast(viewability_rate as float64)                      as viewability_rate,
        cast(ctr as float64)                                   as ctr,
        cast(ecpm as numeric)                                  as ecpm,
        cast(rpm as numeric)                                   as rpm,

        -- Derived: measured fill from raw counts (may differ from reported fill_rate)
        safe_divide(
            cast(impressions as float64),
            cast(ad_requests as float64)
        )                                                       as measured_fill_rate,

        -- Unfilled ad requests (direct revenue loss signal)
        cast(ad_requests as int64) - cast(impressions as int64) as unfilled_requests
    from source
    where
        impressions > 0
        and date is not null
        and publisher_id is not null
)

select * from cleaned
