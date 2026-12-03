-- Date dimension: 2023-01-01 through 2024-12-31
-- Includes advertising seasonality flags useful for RPM trend analysis

with date_spine as (
    select
        date_add(date '2023-01-01', interval n day) as calendar_date
    from unnest(generate_array(0, 729)) as n
)

select
    calendar_date,
    extract(year  from calendar_date)                               as year,
    extract(quarter from calendar_date)                             as quarter,
    extract(month from calendar_date)                               as month,
    format_date('%B', calendar_date)                                as month_name,
    format_date('%b %Y', calendar_date)                             as month_year_label,
    extract(week from calendar_date)                                as week_of_year,
    extract(dayofweek from calendar_date)                           as day_of_week,  -- 1=Sun
    format_date('%A', calendar_date)                                as day_name,

    -- Weekend flag (advertisers spend less on weekends → lower RPMs)
    extract(dayofweek from calendar_date) in (1, 7)                as is_weekend,

    -- Ad industry seasonality
    case
        when extract(month from calendar_date) = 12                then 'peak_holiday'
        when extract(month from calendar_date) = 11                then 'pre_holiday'
        when extract(month from calendar_date) = 10                then 'q4_ramp'
        when extract(month from calendar_date) in (6, 7, 8)       then 'summer'
        when extract(month from calendar_date) = 1                 then 'january_dip'
        else 'standard'
    end                                                             as ad_season,

    -- Quarter label for Looker Studio charts
    concat('Q', extract(quarter from calendar_date), ' ',
           extract(year from calendar_date))                        as quarter_label
from date_spine
