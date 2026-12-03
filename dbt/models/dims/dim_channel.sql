-- Channel reference dimension with metadata about each ad format

select
    channel,
    display_name,
    format_category,
    typical_rpm_low,
    typical_rpm_high,
    is_programmatic
from (
    values
        ('display',    'Display Ads',    'banner',  2.0,  8.0,  true),
        ('video',      'Video Ads',      'video',   8.0,  25.0, true),
        ('native',     'Native Ads',     'native',  3.0,  12.0, true),
        ('mobile_app', 'Mobile In-App',  'mobile',  1.5,  6.0,  true)
) as t(channel, display_name, format_category, typical_rpm_low, typical_rpm_high, is_programmatic)
