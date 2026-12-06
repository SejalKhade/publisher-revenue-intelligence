-- Channel reference dimension with metadata about each ad format

select 'display'    as channel, 'Display Ads'   as display_name, 'banner' as format_category, 2.0  as typical_rpm_low, 8.0  as typical_rpm_high, true as is_programmatic union all
select 'video',                 'Video Ads',                   'video',                      8.0,                   25.0,                                  true union all
select 'native',                'Native Ads',                  'native',                     3.0,                   12.0,                                  true union all
select 'mobile_app',            'Mobile In-App',               'mobile',                     1.5,                   6.0,                                   true
