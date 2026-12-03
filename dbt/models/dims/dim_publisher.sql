-- Publisher dimension with tier ranking and computed attributes

with base as (
    select * from {{ ref('stg_publishers') }}
)

select
    publisher_id,
    publisher_name,
    tier,
    vertical,
    country_hq,
    signup_date,
    is_active,

    -- Tier rank for sorting (1 = highest value tier)
    case tier
        when 'premium'       then 1
        when 'mid_market'    then 2
        when 'mobile_first'  then 3
        when 'video_focused' then 4
        when 'long_tail'     then 5
    end                                 as tier_rank,

    -- Tenure category based on signup date
    case
        when date_diff(current_date(), signup_date, month) >= 24 then 'established'
        when date_diff(current_date(), signup_date, month) >= 12 then 'growing'
        else 'new'
    end                                 as tenure_category,

    date_diff(current_date(), signup_date, day) as days_since_signup
from base
