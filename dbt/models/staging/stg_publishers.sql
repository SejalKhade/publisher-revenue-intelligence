-- Staging: clean publisher reference table

with source as (
    select * from {{ source('raw', 'publishers') }}
)

select
    publisher_id,
    trim(publisher_name)        as publisher_name,
    lower(trim(tier))           as tier,
    lower(trim(vertical))       as vertical,
    upper(trim(country_hq))     as country_hq,
    cast(signup_date as date)   as signup_date,
    cast(is_active as boolean)  as is_active
from source
where publisher_id is not null
