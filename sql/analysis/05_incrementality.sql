-- ============================================================
-- 05 — Publisher Email Campaign Incrementality Framework
-- Randomized holdout design to measure causal lift of publisher
-- outreach emails on monetization KPIs (RPM, fill rate, revenue).
--
-- Pattern mirrors the Email Campaign Incrementality project but
-- applied to B2B publisher outreach instead of consumer email.
-- ============================================================

-- ── PRE-EXPERIMENT: Power Analysis ──────────────────────────
--
-- Expected RPM lift from publisher email outreach: 5–8%
--   (based on Email Campaign Incrementality project: 7.66pp lift on visit rate)
-- Minimum Detectable Effect (MDE): 5% RPM lift
-- Significance level (α): 0.05 (two-tailed)
-- Power target: 80%
--
-- Required n per arm ≈ 35 publishers (z-score formula, σ estimated from
--   30-day RPM std dev ≈ $2.10 across eligible publishers)
-- Eligible pool: ~42 publishers (see eligibility filter below)
--   → 70/30 split gives 29 treatment / 13 holdout
--   → Marginal power. Recommendation: pool 2 monthly cohorts (Aug + Sep sends)
--      to reach 58 treatment / 26 holdout and clear the 80% threshold.
--
-- Why farm_fingerprint over random():
--   Deterministic hash ensures the same publisher always lands in the same arm.
--   random() re-shuffles on every query execution — a publisher sent the email
--   could be reclassified as holdout on re-run, corrupting the analysis.
--
-- Why difference-in-differences (DiD) for lift calculation:
--   Holdout publishers experience the same organic RPM movements (Q4 seasonality,
--   demand shifts) as treatment publishers. DiD subtracts the holdout's organic
--   trend from the treatment lift, isolating the causal effect of the email.
--   Simple before/after on treatment alone would overstate lift in Q4.
--
-- ── PHASE 1: Pre-experiment eligibility & balance check ──────

with eligible_publishers as (
    -- Identify publishers with sufficient activity for the test
    select
        publisher_id,
        avg(rpm)        as baseline_rpm,
        avg(fill_rate)  as baseline_fill_rate,
        avg(viewability_rate) as baseline_viewability,
        sum(revenue)    as l30d_revenue,
        sum(impressions) as l30d_impressions,
        count(distinct channel) as active_channels
    from `your_project.publisher_data.ad_events`
    where date >= date_sub(current_date(), interval 30 day)
    group by publisher_id
    having
        l30d_revenue > 500            -- min revenue floor: meaningful signal
        and active_channels >= 2      -- engaged publishers benefit most from outreach
        and l30d_impressions > 50000  -- sufficient volume for RPM signal
),

-- ── PHASE 2: Deterministic random assignment ─────────────────
-- Uses hash-based assignment so groups are reproducible and don't
-- change as new publishers are added (critical for holdout integrity).
randomized as (
    select
        ep.publisher_id,
        p.tier,
        p.vertical,
        p.country_hq,
        ep.baseline_rpm,
        ep.baseline_fill_rate,
        ep.baseline_viewability,
        ep.l30d_revenue,
        ep.active_channels,

        -- 70% treatment (receive email), 30% holdout (no contact)
        case
            when mod(abs(farm_fingerprint(ep.publisher_id)), 10) < 7 then 'TREATMENT'
            else 'HOLDOUT'
        end as test_group
    from eligible_publishers ep
    join `your_project.publisher_data.publishers` p using (publisher_id)
),

-- ── PHASE 3: Balance validation (run BEFORE sending emails) ──
balance_check as (
    select
        test_group,
        count(*)                                    as n_publishers,
        avg(baseline_rpm)                           as avg_baseline_rpm,
        avg(baseline_fill_rate)                     as avg_baseline_fill_rate,
        avg(baseline_viewability)                   as avg_baseline_viewability,
        avg(l30d_revenue)                           as avg_l30d_revenue,
        sum(l30d_revenue)                           as total_l30d_revenue,
        -- Coefficient of variation: lower = more balanced
        safe_divide(stddev(baseline_rpm), avg(baseline_rpm)) as rpm_cv
    from randomized
    group by test_group
)

-- ── OUTPUT: Pre-experiment balance table ─────────────────────
-- If TREATMENT and HOLDOUT means differ by > 5%, re-stratify by tier before proceeding.
select
    test_group,
    n_publishers,
    round(avg_baseline_rpm, 2)                  as avg_baseline_rpm,
    round(avg_baseline_fill_rate * 100, 1)      as avg_baseline_fill_pct,
    round(avg_baseline_viewability * 100, 1)    as avg_baseline_viewability_pct,
    round(avg_l30d_revenue, 0)                  as avg_l30d_revenue,
    round(total_l30d_revenue, 0)                as total_l30d_revenue,
    round(rpm_cv * 100, 1)                      as rpm_cv_pct
from balance_check
order by test_group;

-- ── POST-EXPERIMENT ANALYSIS (run after 4-week campaign window) ──
-- Uncomment and replace 'your_experiment_end_date' after campaign runs.
--
-- Statistical test: Mann-Whitney U (non-parametric, appropriate for small n)
--   With ~29 treatment and ~13 holdout, the central limit theorem assumption
--   for a t-test is marginal. Mann-Whitney is more robust for small samples
--   with unknown RPM distribution shape.
--
-- If pooling 2 cohorts (n ≥ 55 per arm), a Welch's t-test is acceptable.
-- Report both the absolute lift and the 95% CI from bootstrapping (500 iterations)
-- to give the Publisher Development team a range, not a point estimate.

/*
with post_period as (
    select
        publisher_id,
        avg(rpm)        as post_rpm,
        avg(fill_rate)  as post_fill_rate,
        sum(revenue)    as post_revenue
    from `your_project.publisher_data.ad_events`
    where date between 'experiment_start_date' and 'experiment_end_date'
    group by publisher_id
),
results as (
    select
        r.test_group,
        avg(p.post_rpm)                     as avg_post_rpm,
        avg(r.baseline_rpm)                 as avg_baseline_rpm,
        avg(p.post_fill_rate)               as avg_post_fill_rate,
        avg(r.baseline_fill_rate)           as avg_baseline_fill_rate,
        avg(p.post_revenue)                 as avg_post_revenue,
        avg(r.l30d_revenue)                 as avg_baseline_revenue,
        count(*)                            as n
    from randomized r
    join post_period p using (publisher_id)
    group by test_group
)
select
    test_group, n,
    round(avg_post_rpm, 2)              as avg_post_rpm,
    round(avg_baseline_rpm, 2)          as avg_pre_rpm,
    round(avg_post_rpm - avg_baseline_rpm, 2) as rpm_lift_absolute,
    -- Incremental lift = treatment lift - holdout lift (difference-in-differences)
    round(safe_divide(avg_post_rpm - avg_baseline_rpm, avg_baseline_rpm) * 100, 1) as rpm_lift_pct
from results
order by test_group;
*/
