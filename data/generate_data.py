#!/usr/bin/env python3
"""
Publisher Revenue Intelligence — Synthetic Data Generator
Generates realistic AdSense/Ad Manager-style publisher ad performance data.

Outputs (in sample_data/):
  publishers.csv       — 50 publishers across 5 monetization tiers
  ad_events.csv        — daily metrics by publisher × channel (146k rows)
  geo_performance.csv  — monthly metrics by publisher × country (12k rows)

Usage:
  python generate_data.py
"""

import os
import pandas as pd
import numpy as np
from datetime import datetime, timedelta

np.random.seed(42)

# ── Config ───────────────────────────────────────────────────────────────────
START_DATE = datetime(2023, 1, 1)
END_DATE   = datetime(2024, 12, 31)

CHANNELS = {
    'display':    {'rpm_base': 4.5,  'imp_share': 0.50, 'viewability': 0.65, 'ctr_base': 0.008},
    'video':      {'rpm_base': 12.0, 'imp_share': 0.15, 'viewability': 0.78, 'ctr_base': 0.018},
    'native':     {'rpm_base': 6.0,  'imp_share': 0.20, 'viewability': 0.72, 'ctr_base': 0.014},
    'mobile_app': {'rpm_base': 3.5,  'imp_share': 0.15, 'viewability': 0.60, 'ctr_base': 0.006},
}

PUBLISHER_TIERS = {
    'premium':       {'rpm_mult': 2.5,  'fill_base': 0.95, 'imp_base': 5_000_000, 'n': 5},
    'mid_market':    {'rpm_mult': 1.5,  'fill_base': 0.88, 'imp_base': 1_500_000, 'n': 15},
    'long_tail':     {'rpm_mult': 0.75, 'fill_base': 0.78, 'imp_base': 300_000,   'n': 20},
    'mobile_first':  {'rpm_mult': 1.1,  'fill_base': 0.85, 'imp_base': 800_000,   'n': 6},
    'video_focused': {'rpm_mult': 1.8,  'fill_base': 0.76, 'imp_base': 600_000,   'n': 4},
}

GEOS = {
    'US': {'weight': 0.45, 'rpm_factor': 1.40},
    'UK': {'weight': 0.12, 'rpm_factor': 1.20},
    'CA': {'weight': 0.07, 'rpm_factor': 1.10},
    'AU': {'weight': 0.06, 'rpm_factor': 1.10},
    'DE': {'weight': 0.06, 'rpm_factor': 1.00},
    'FR': {'weight': 0.05, 'rpm_factor': 0.90},
    'IN': {'weight': 0.06, 'rpm_factor': 0.40},
    'BR': {'weight': 0.05, 'rpm_factor': 0.50},
    'MX': {'weight': 0.04, 'rpm_factor': 0.60},
    'JP': {'weight': 0.04, 'rpm_factor': 1.00},
}

VERTICALS = ['news', 'entertainment', 'sports', 'finance', 'lifestyle', 'tech', 'gaming']

NAME_PREFIXES = [
    'MediaGroup', 'DigitalPress', 'ContentCo', 'PubNetwork', 'AdMedia',
    'WebPublish', 'ClickStream', 'ViewPoint', 'ReachMedia', 'InfoGraph',
    'ViralNet', 'BuzzMedia', 'TrendPub', 'DataPress', 'OpenMedia',
]


def seasonality_factor(date):
    """Model realistic advertising seasonality: Q4 peak, January dip, weekend discount."""
    monthly = {
        1: 0.72, 2: 0.80, 3: 0.88, 4: 0.90,  5: 0.92, 6: 0.88,
        7: 0.85, 8: 0.87, 9: 0.93, 10: 1.05, 11: 1.18, 12: 1.25,
    }[date.month]
    dow = 0.85 if date.weekday() >= 5 else 1.0
    return monthly * dow


def generate_publishers():
    rows, pub_id = [], 1
    for tier, props in PUBLISHER_TIERS.items():
        for _ in range(props['n']):
            prefix = NAME_PREFIXES[pub_id % len(NAME_PREFIXES)]
            rows.append({
                'publisher_id':       f'PUB{pub_id:04d}',
                'publisher_name':     f'{prefix}_{tier[:3].upper()}_{pub_id:03d}',
                'tier':               tier,
                'vertical':           VERTICALS[pub_id % len(VERTICALS)],
                'country_hq':         np.random.choice(
                                          list(GEOS.keys()),
                                          p=[g['weight'] for g in GEOS.values()]
                                      ),
                'signup_date':        (START_DATE - timedelta(days=int(np.random.uniform(30, 1800)))).strftime('%Y-%m-%d'),
                'is_active':          1,
                '_rpm_mult':          props['rpm_mult'],    # internal, dropped before export
                '_fill_base':         props['fill_base'],
                '_imp_base':          props['imp_base'],
            })
            pub_id += 1
    return pd.DataFrame(rows)


def generate_ad_events(publishers_df):
    dates = pd.date_range(START_DATE, END_DATE, freq='D')
    records = []

    for _, pub in publishers_df.iterrows():
        pub_rpm_noise   = np.random.uniform(0.85, 1.15)
        pub_fill_noise  = np.random.uniform(0.97, 1.03)

        for date in dates:
            season = seasonality_factor(date)

            for channel, ch in CHANNELS.items():
                imp_base    = pub['_imp_base'] * ch['imp_share']
                impressions = max(1, int(imp_base * season * np.random.uniform(0.88, 1.12)))

                fill_rate   = float(np.clip(
                    pub['_fill_base'] * pub_fill_noise * np.random.uniform(0.93, 1.04),
                    0.50, 0.99
                ))
                ad_requests = max(impressions, int(impressions / fill_rate))

                rpm = float(
                    ch['rpm_base']
                    * pub['_rpm_mult']
                    * pub_rpm_noise
                    * season
                    * np.random.uniform(0.90, 1.10)
                )
                revenue     = round(impressions * rpm / 1000, 2)
                viewability = float(np.clip(ch['viewability'] * np.random.uniform(0.93, 1.07), 0.40, 0.99))
                ctr         = round(float(ch['ctr_base'] * np.random.uniform(0.70, 1.30)), 5)
                ecpm        = round(revenue * 1000 / impressions, 2)

                records.append({
                    'date':             date.strftime('%Y-%m-%d'),
                    'publisher_id':     pub['publisher_id'],
                    'channel':          channel,
                    'ad_requests':      ad_requests,
                    'impressions':      impressions,
                    'revenue':          revenue,
                    'fill_rate':        round(fill_rate, 4),
                    'viewability_rate': round(viewability, 4),
                    'ctr':              ctr,
                    'ecpm':             ecpm,
                    'rpm':              round(rpm, 2),
                })

    return pd.DataFrame(records)


def generate_geo_performance(publishers_df):
    months = pd.date_range(START_DATE, END_DATE, freq='MS')
    records = []

    for _, pub in publishers_df.iterrows():
        pub_rpm_noise = np.random.uniform(0.90, 1.10)

        for month in months:
            season = seasonality_factor(month)

            for geo, geo_props in GEOS.items():
                total_imp = int(
                    pub['_imp_base']
                    * geo_props['weight']
                    * season
                    * np.random.uniform(0.85, 1.15)
                    * 30
                )
                rpm = round(
                    4.5
                    * pub['_rpm_mult']
                    * geo_props['rpm_factor']
                    * pub_rpm_noise
                    * np.random.uniform(0.90, 1.10),
                    2
                )
                revenue = round(total_imp * rpm / 1000, 2)

                records.append({
                    'month':        month.strftime('%Y-%m'),
                    'publisher_id': pub['publisher_id'],
                    'country':      geo,
                    'impressions':  total_imp,
                    'revenue':      revenue,
                    'rpm':          rpm,
                })

    return pd.DataFrame(records)


def main():
    out_dir = os.path.join(os.path.dirname(__file__), 'sample_data')
    os.makedirs(out_dir, exist_ok=True)

    print('Generating publishers...')
    pubs = generate_publishers()
    export_cols = [c for c in pubs.columns if not c.startswith('_')]
    pubs[export_cols].to_csv(os.path.join(out_dir, 'publishers.csv'), index=False)
    print(f'  {len(pubs)} publishers written')

    print('Generating ad events (this takes ~30s)...')
    events = generate_ad_events(pubs)
    events.to_csv(os.path.join(out_dir, 'ad_events.csv'), index=False)
    print(f'  {len(events):,} rows written')

    print('Generating geo performance...')
    geo = generate_geo_performance(pubs)
    geo.to_csv(os.path.join(out_dir, 'geo_performance.csv'), index=False)
    print(f'  {len(geo):,} rows written')

    # Quick sanity stats
    print('\n── Dataset summary ──────────────────')
    print(f"Date range:    {events['date'].min()} → {events['date'].max()}")
    print(f"Publishers:    {events['publisher_id'].nunique()}")
    print(f"Total revenue: ${events['revenue'].sum():,.0f}")
    print(f"Avg RPM:       ${events['rpm'].mean():.2f}")
    print(f"Avg fill rate: {events['fill_rate'].mean()*100:.1f}%")
    print(f"Avg viewability:{events['viewability_rate'].mean()*100:.1f}%")
    print('Done.')


if __name__ == '__main__':
    main()
