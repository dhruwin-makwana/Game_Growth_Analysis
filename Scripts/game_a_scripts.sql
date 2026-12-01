----------Q1 Queries

-- ============================================================================
-- STEP 1: Revenue Integrity & Monotonicity Audit (Mature Cohorts, Both Games)
-- Purpose:
--   Audit mature cohorts on Game A and Game B before scaling or computing LTV/ROAS.
-- Checks:
--   1. Mediation ad revenue (ad_rev_dN) never exceeds all-sources ad revenue
--      (ad_rev_all_sources_dN) at D0, D7, or D30 on mature cohorts.
--   2. Cumulative mediation ad revenue is non-decreasing (monotonic) across
--      D0 -> D7 -> D30 for cohorts mature through D30 (install_date <= '2025-08-29').
-- Why:
--   Catches upstream data corruption or ordering bugs early and gives exact
--   evidence for the Data Problems section. Zero violations here confirms the
--   raw revenue columns are clean enough to scale.
-- ============================================================================
WITH combined AS (
    SELECT 'Game A' AS game, install_date, network, platform, country, installs,
           ad_rev_d0, ad_rev_all_sources_d0,
           ad_rev_d7, ad_rev_all_sources_d7,
           ad_rev_d30, ad_rev_all_sources_d30
    FROM a_game_cohorts
    UNION ALL
    SELECT 'Game B' AS game, install_date, network, platform, country, installs,
           ad_rev_d0, ad_rev_all_sources_d0,
           ad_rev_d7, ad_rev_all_sources_d7,
           ad_rev_d30, ad_rev_all_sources_d30
    FROM b_game_cohorts
)
SELECT
    game,
    COUNT(*) FILTER (WHERE install_date <= '2025-09-28' AND ad_rev_d0 > ad_rev_all_sources_d0) AS d0_violations,
    COUNT(*) FILTER (WHERE install_date <= '2025-09-21' AND ad_rev_d7 > ad_rev_all_sources_d7) AS d7_violations,
    COUNT(*) FILTER (WHERE install_date <= '2025-08-29' AND ad_rev_d30 > ad_rev_all_sources_d30) AS d30_violations,
    COUNT(*) FILTER (WHERE install_date <= '2025-08-29' AND (ad_rev_d30 < ad_rev_d7 OR ad_rev_d7 < ad_rev_d0)) AS d30_d7_d0_violations,
    ROUND(SUM(ad_rev_d30) FILTER (WHERE install_date <= '2025-08-29')::numeric, 2) AS total_med_d30,
    ROUND(SUM(ad_rev_all_sources_d30) FILTER (WHERE install_date <= '2025-08-29')::numeric, 2) AS total_all_sources_d30
FROM combined
GROUP BY game;


-- ============================================================================
-- STEP 2: Create Scaled Cohort Revenue View (`vw_game_a_scaled`)
-- Purpose:
--   Build a reusable cohort revenue view across D0..D180 for Game A.
-- Why:
--   All-sources ad revenue (`ad_rev_all_sources_dN`) is only available through D30,
--   whereas mediation ad revenue (`ad_rev_dN`) and IAP revenue (`iap_rev_dN`)
--   continue through D180.
-- How post-D30 ad revenue is bounded:
--   - D0..D30: Exact observed total revenue (`ad_rev_all_sources_dN + iap_rev_dN`).
--   - D60..D180 `_low` (Additive Floor): Preserves `ad_rev_all_sources_d30`, adds
--     the observed post-D30 mediation incremental lift (`ad_rev_dN - ad_rev_d30`),
--     and adds `iap_rev_dN`. Used as our conservative primary baseline.
--   - D60..D180 `_high` (D30 Ratio-Scaled): Multiplies `ad_rev_dN` by the D30
--     all-sources-to-mediation ratio when `ad_rev_d30 > 0` (falling back to the
--     additive floor when `ad_rev_d30 = 0`), plus `iap_rev_dN`. Represents an
--     upper-bound sensitivity estimate.
-- Note:
--   Left unpruned at the grain level so total cohort volume/revenue remains
--   intact if needed; paid-cell filtering is applied at query time.
-- ============================================================================
CREATE OR REPLACE VIEW vw_game_a_scaled AS
SELECT
    install_date,
    platform,
    country,
    network,
    campaign_id,
    installs,
    -- Exact Observed Total Revenue (d0 through d30)
    ROUND((ad_rev_all_sources_d0 + iap_rev_d0)::numeric, 4) AS total_rev_d0,
    ROUND((ad_rev_all_sources_d7 + iap_rev_d7)::numeric, 4) AS total_rev_d7,
    ROUND((ad_rev_all_sources_d30 + iap_rev_d30)::numeric, 4) AS total_rev_d30,
    -- D60 Lower (Additive Floor) & Upper (D30 Ratio-Scaled)
    ROUND(((ad_rev_all_sources_d30 + (ad_rev_d60 - ad_rev_d30)) + iap_rev_d60)::numeric, 4) AS total_rev_d60_low,
    ROUND((
        CASE WHEN ad_rev_d30 > 0 THEN (ad_rev_d60 * (ad_rev_all_sources_d30 / ad_rev_d30)) + iap_rev_d60
             ELSE (ad_rev_all_sources_d30 + (ad_rev_d60 - ad_rev_d30)) + iap_rev_d60 END
    )::numeric, 4) AS total_rev_d60_high,
    -- D90 Lower (Additive Floor) & Upper (D30 Ratio-Scaled)
    ROUND(((ad_rev_all_sources_d30 + (ad_rev_d90 - ad_rev_d30)) + iap_rev_d90)::numeric, 4) AS total_rev_d90_low,
    ROUND((
        CASE WHEN ad_rev_d30 > 0 THEN (ad_rev_d90 * (ad_rev_all_sources_d30 / ad_rev_d30)) + iap_rev_d90
             ELSE (ad_rev_all_sources_d30 + (ad_rev_d90 - ad_rev_d30)) + iap_rev_d90 END
    )::numeric, 4) AS total_rev_d90_high,
    -- D120 Lower (Additive Floor) & Upper (D30 Ratio-Scaled)
    ROUND(((ad_rev_all_sources_d30 + (ad_rev_d120 - ad_rev_d30)) + iap_rev_d120)::numeric, 4) AS total_rev_d120_low,
    ROUND((
        CASE WHEN ad_rev_d30 > 0 THEN (ad_rev_d120 * (ad_rev_all_sources_d30 / ad_rev_d30)) + iap_rev_d120
             ELSE (ad_rev_all_sources_d30 + (ad_rev_d120 - ad_rev_d30)) + iap_rev_d120 END
    )::numeric, 4) AS total_rev_d120_high,
    -- D180 Lower (Additive Floor) & Upper (D30 Ratio-Scaled)
    ROUND(((ad_rev_all_sources_d30 + (ad_rev_d180 - ad_rev_d30)) + iap_rev_d180)::numeric, 4) AS total_rev_d180_low,
    ROUND((
        CASE WHEN ad_rev_d30 > 0 THEN (ad_rev_d180 * (ad_rev_all_sources_d30 / ad_rev_d30)) + iap_rev_d180
             ELSE (ad_rev_all_sources_d30 + (ad_rev_d180 - ad_rev_d30)) + iap_rev_d180 END
    )::numeric, 4) AS total_rev_d180_high
FROM a_game_cohorts;


-- ============================================================================
-- STEP 3: Platform-Level Install Reconciliation (UA vs. Cohorts)
-- Purpose:
--   Compare MMP installs (`installs_mmp`), self-reported network installs
--   (`installs_network_reported`), and cohort installs (`installs`) by platform.
-- Why:
--   Determines which install metric is most reliable for CPI (`installs_mmp`),
--   surfaces discrepancies vs. network-reported or cohort installs, and checks
--   platform coverage (e.g., Android/iOS vs. smaller platforms like android-tv)
--   before deciding whether any platform should be excluded.
-- ============================================================================
WITH ua_plat AS (
    SELECT
        platform,
        SUM(COALESCE(installs_mmp, 0)) AS mmp_installs,
        SUM(COALESCE(installs_network_reported, 0)) AS net_reported_installs,
        ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS total_cost
    FROM a_game_ua_daily
    GROUP BY 1
),
coh_plat AS (
    SELECT
        platform,
        SUM(COALESCE(installs, 0)) AS cohort_installs
    FROM a_game_cohorts
    GROUP BY 1
)
SELECT
    COALESCE(u.platform, c.platform) AS platform,
    COALESCE(u.mmp_installs, 0) AS mmp_installs,
    COALESCE(u.net_reported_installs, 0) AS net_reported_installs,
    COALESCE(c.cohort_installs, 0) AS cohort_installs,
    (COALESCE(c.cohort_installs, 0) - COALESCE(u.mmp_installs, 0)) AS diff_coh_minus_mmp,
    ROUND((
        (COALESCE(c.cohort_installs, 0) - COALESCE(u.mmp_installs, 0))::numeric
        / NULLIF(u.mmp_installs, 0) * 100
    ), 1) AS pct_diff_coh_vs_mmp,
    COALESCE(u.total_cost, 0) AS total_cost
FROM ua_plat u
FULL OUTER JOIN coh_plat c ON u.platform = c.platform
ORDER BY mmp_installs DESC;


-- ============================================================================
-- STEP 4: Daily Install Reconciliation (UA Date vs. Cohort Install Date)
-- Purpose:
--   List dates where daily MMP installs (`a_game_ua_daily.date`) and daily
--   cohort installs (`a_game_cohorts.install_date`) do not match (`diff != 0`).
-- Why:
--   Identifies date-level timing/ingestion/attribution mismatches so we can
--   quantify them in the Data Problems audit and keep UA spend/CPI aligned with
--   UA data while cohort LTV is computed from mature cohort installs.
-- ============================================================================
WITH ua_dt AS (
    SELECT
        date,
        SUM(COALESCE(installs_mmp, 0)) AS mmp_installs,
        ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS total_cost
    FROM a_game_ua_daily
    GROUP BY 1
),
coh_dt AS (
    SELECT
        install_date,
        SUM(COALESCE(installs, 0)) AS cohort_installs
    FROM a_game_cohorts
    GROUP BY 1
)
SELECT
    COALESCE(u.date, c.install_date) AS install_date,
    COALESCE(u.mmp_installs, 0) AS mmp_installs,
    COALESCE(c.cohort_installs, 0) AS cohort_installs,
    (COALESCE(c.cohort_installs, 0) - COALESCE(u.mmp_installs, 0)) AS diff_coh_minus_mmp,
    COALESCE(u.total_cost, 0) AS total_cost
FROM ua_dt u
FULL OUTER JOIN coh_dt c ON u.date = c.install_date
WHERE ABS(COALESCE(c.cohort_installs, 0) - COALESCE(u.mmp_installs, 0)) > 0
ORDER BY install_date;


-- ============================================================================
-- STEP 5: Zero-Cost Rows With Installs Audit
-- Purpose:
--   Inspect rows in `a_game_ua_daily` where `cost = 0` but installs exist.
-- Why:
--   Distinguishes naturally zero-cost channels (`Organic`, `Unattributed`,
--   `Store-Search`) from paid networks (`Net-A`, `Net-B`, etc.) that have
--   zero-cost rows—often late/tail MMP attributions or unbilled/free rows.
--   Kept in total install/revenue counts, while non-paid channels are excluded
--   from paid CPI so organic volume does not artificially lower paid CPI.
-- ============================================================================
SELECT
    network,
    platform,
    COUNT(*) AS row_count,
    SUM(COALESCE(installs_mmp, 0)) AS mmp_installs,
    SUM(COALESCE(installs_network_reported, 0)) AS net_installs,
    ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS total_cost
FROM a_game_ua_daily
WHERE COALESCE(cost, 0) = 0
  AND (COALESCE(installs_mmp, 0) > 0 OR COALESCE(installs_network_reported, 0) > 0)
GROUP BY 1, 2
ORDER BY mmp_installs DESC;



------Step to see wether unattributed has any cost becuase unattribted can also be a network.

select platform,
	Count(*) as row_count
from a_game_ua_daily
where platform = 'Unattributed'
	and cost > 0
group by 1


-- ============================================================================
-- STEP 6: Initial Cell-Level Paid CPI Calculation (Country x Platform x Network)
-- Purpose:
--   Compute cumulative `paid_spend`, `paid_mmp_installs`, and `paid_cpi` across
--   solo countries (no country grouping) for paid networks only.
-- Why:
--   Excludes `'Organic'`, `'Unattributed'`, and `'Store-Search'` so non-paid
--   traffic does not dilute paid CPI, keeps solo countries for clear market-level
--   inspection, and uses `NULLIF` to prevent division-by-zero errors.
-- ============================================================================
SELECT
    country,
    platform,
    network,
    SUM(COALESCE(cost, 0)) AS paid_spend,
    SUM(COALESCE(installs_mmp, 0)) AS paid_mmp_installs,
    ROUND((
        SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0)
    )::numeric, 4) AS paid_cpi
FROM a_game_ua_daily
WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
GROUP BY 1, 2, 3;


-- ============================================================================
-- STEP 7: Pinpoint Paid-Network Cells With $0 Total Spend and Installs > 0
-- Purpose:
--   Isolate `(country, platform, network)` cells where cumulative cost across
--   the entire period equals $0 despite MMP installs being recorded.
-- Why:
--   Because we group across all dates, these are not just single-day click-to-
--   install lags—they reflect unbilled/missing cost feeds, cross-promo/free
--   placements, or attribution spillover with no recorded ad spend. Flagging
--   them explains why `paid_cpi` would be 0 or NULL on these grains.
-- ============================================================================
SELECT
    country,
    platform,
    network,
    SUM(COALESCE(installs_mmp, 0)) AS paid_mmp_installs,
    ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS paid_spend
FROM a_game_ua_daily
WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
GROUP BY 1, 2, 3
HAVING COALESCE(SUM(cost), 0) = 0
   AND SUM(COALESCE(installs_mmp, 0)) > 0
ORDER BY paid_mmp_installs DESC;


-- ============================================================================
-- STEP 8: Isolate `true_paid_cells` (Valid Paid Spend & Non-Zero Paid CPI)
-- Purpose:
--   Wrap cell-level paid UA metrics in `ua_cell` and filter to `true_paid_cells`
--   where both `paid_spend > 0` and `paid_cpi > 0`.
-- Why:
--   A paid cell with $0 spend (whether from zero-cost installs only or cost rows
--   with zero installs) cannot produce a meaningful paid CPI or paid ROAS (`LTV / CPI`).
--   Filtering to `true_paid_cells` gives a clean set of valid paid grains for
--   paid ROAS and budget allocation decisions.
-- ============================================================================
WITH ua_cell AS (
    SELECT
        country,
        platform,
        network,
        SUM(COALESCE(cost, 0)) AS paid_spend,
        SUM(COALESCE(installs_mmp, 0)) AS paid_mmp_installs,
        ROUND((
            SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0)
        )::numeric, 4) AS paid_cpi
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
true_paid_cells AS (
    SELECT *
    FROM ua_cell
    WHERE COALESCE(paid_spend, 0) > 0
)
SELECT *
FROM true_paid_cells
ORDER BY paid_spend DESC;


-- ============================================================================
-- STEP 9: Materiality Check of Excluded vs. Included Paid Grains on Revenue
-- Purpose:
--   Compare `Included (True Paid)` grains against `Excluded (Zero Spend / Invalid CPI)`
--   paid grains in terms of cell count, cohort installs, mature D30 revenue, and
--   mature D120 (`_low`) revenue in `vw_game_a_scaled`.
-- Why:
--   Verifies whether excluding the zero-spend / invalid-CPI paid grains leaves
--   behind material revenue. Here, the excluded grains represent a negligible
--   share of installs and mature revenue, confirming it is safe to exclude them
--   from paid ROAS/scaling metrics while documenting their exact impact.
-- ============================================================================
WITH ua_cell AS (
    SELECT
        country,
        platform,
        network,
        ROUND((
            SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0)
        )::numeric, 4) AS paid_cpi,
        SUM(COALESCE(cost, 0)) AS paid_spend
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
true_paid_cells AS (
    SELECT country, platform, network
    FROM ua_cell
    WHERE COALESCE(paid_spend, 0) > 0
)
SELECT
    CASE WHEN t.country IS NOT NULL THEN 'Included (True Paid)' ELSE 'Excluded (Zero Spend / Invalid CPI)' END AS grain_status,
    COUNT(DISTINCT (c.country, c.platform, c.network)) AS cell_count,
    SUM(c.installs) AS cohort_installs,
    ROUND(SUM(c.total_rev_d30) FILTER (WHERE c.install_date <= '2025-08-29')::numeric, 2) AS rev_d30_mature,
    ROUND(SUM(c.total_rev_d120_low) FILTER (WHERE c.install_date <= '2025-05-31')::numeric, 2) AS rev_d120_low_mature
FROM vw_game_a_scaled c
LEFT JOIN true_paid_cells t
    ON c.country = t.country
   AND c.platform = t.platform
   AND c.network = t.network
WHERE c.network NOT IN ('Organic', 'Unattributed', 'Store-Search')
GROUP BY 1;


-- ============================================================================
-- STEP 10: Mature LTV & ROAS on `true_paid_cells` Across Horizons (D7..D180)
-- Purpose:
--   Inner-join `vw_game_a_scaled` to `true_paid_cells` BEFORE aggregating so
--   excluded zero-spend/invalid-CPI grains are excluded from paid cohort revenue
--   and installs, then compute mature LTV (`rev / mature_installs`) and ROAS%
--   (`(LTV / paid_cpi) * 100`) using strict maturity cutoffs:
--     - D7:   install_date <= '2025-09-21'
--     - D30:  install_date <= '2025-08-29'
--     - D120: install_date <= '2025-05-31' (both `_low` and `_high` bounds)
--     - D180: install_date <= '2025-04-01' (both `_low` and `_high` bounds)
-- Why:
--   Ensures every cohort included in a given day's LTV/ROAS has actually had
--   enough elapsed days to reach that milestone (preventing immature downward
--   bias), while also computing D120/D180 metrics to support downstream model
--   validation. Newer cells without cohorts old enough for D120/D180 naturally
--   show NULL for those longer horizons.
-- ============================================================================
WITH ua_cell AS (
    SELECT
        country,
        platform,
        network,
        ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS paid_spend,
        SUM(COALESCE(installs_mmp, 0)) AS paid_mmp_installs,
        ROUND((
            SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0)
        )::numeric, 4) AS paid_cpi
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
true_paid_cells AS (
    SELECT
        country,
        platform,
        network,
        paid_spend,
        paid_mmp_installs,
        paid_cpi
    FROM ua_cell
    WHERE COALESCE(paid_spend, 0) > 0
),
-- Filter cohort view to true_paid_cells BEFORE aggregating mature installs & revenue
filtered_cohort_cell AS (
    SELECT
        c.country,
        c.platform,
        c.network,
        -- Mature cohort installs per horizon cutoff
        SUM(c.installs) FILTER (WHERE c.install_date <= '2025-09-21') AS inst_d7,
        SUM(c.installs) FILTER (WHERE c.install_date <= '2025-08-29') AS inst_d30,
        SUM(c.installs) FILTER (WHERE c.install_date <= '2025-05-31') AS inst_d120,
        SUM(c.installs) FILTER (WHERE c.install_date <= '2025-04-01') AS inst_d180,
        -- Mature revenue per horizon cutoff
        SUM(c.total_rev_d7) FILTER (WHERE c.install_date <= '2025-09-21') AS rev_d7,
        SUM(c.total_rev_d30) FILTER (WHERE c.install_date <= '2025-08-29') AS rev_d30,
        SUM(c.total_rev_d120_low) FILTER (WHERE c.install_date <= '2025-05-31') AS rev_d120_low,
        SUM(c.total_rev_d120_high) FILTER (WHERE c.install_date <= '2025-05-31') AS rev_d120_high,
        SUM(c.total_rev_d180_low) FILTER (WHERE c.install_date <= '2025-04-01') AS rev_d180_low,
        SUM(c.total_rev_d180_high) FILTER (WHERE c.install_date <= '2025-04-01') AS rev_d180_high
    FROM vw_game_a_scaled c
    INNER JOIN true_paid_cells t
        ON c.country = t.country
       AND c.platform = t.platform
       AND c.network = t.network
    WHERE c.network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
)
SELECT
    t.country,
    t.platform,
    t.network,
    t.paid_spend,
    t.paid_mmp_installs,
    t.paid_cpi,
    -- Mature LTV = Mature Revenue / Mature Cohort Installs
    ROUND((fc.rev_d7 / NULLIF(fc.inst_d7, 0))::numeric, 4) AS ltv_d7,
    ROUND((fc.rev_d30 / NULLIF(fc.inst_d30, 0))::numeric, 4) AS ltv_d30,
    ROUND((fc.rev_d120_low / NULLIF(fc.inst_d120, 0))::numeric, 4) AS ltv_d120_low,
    ROUND((fc.rev_d120_high / NULLIF(fc.inst_d120, 0))::numeric, 4) AS ltv_d120_high,
    ROUND((fc.rev_d180_low / NULLIF(fc.inst_d180, 0))::numeric, 4) AS ltv_d180_low,
    ROUND((fc.rev_d180_high / NULLIF(fc.inst_d180, 0))::numeric, 4) AS ltv_d180_high,
    -- Mature ROAS (%) = (Mature LTV / Paid CPI) * 100
    ROUND(((fc.rev_d7 / NULLIF(fc.inst_d7, 0)) / NULLIF(t.paid_cpi, 0) * 100)::numeric, 1) AS roas_d7_pct,
    ROUND(((fc.rev_d30 / NULLIF(fc.inst_d30, 0)) / NULLIF(t.paid_cpi, 0) * 100)::numeric, 1) AS roas_d30_pct,
    ROUND(((fc.rev_d120_low / NULLIF(fc.inst_d120, 0)) / NULLIF(t.paid_cpi, 0) * 100)::numeric, 1) AS roas_d120_low_pct,
    ROUND(((fc.rev_d120_high / NULLIF(fc.inst_d120, 0)) / NULLIF(t.paid_cpi, 0) * 100)::numeric, 1) AS roas_d120_high_pct,
    ROUND(((fc.rev_d180_low / NULLIF(fc.inst_d180, 0)) / NULLIF(t.paid_cpi, 0) * 100)::numeric, 1) AS roas_d180_low_pct,
    ROUND(((fc.rev_d180_high / NULLIF(fc.inst_d180, 0)) / NULLIF(t.paid_cpi, 0) * 100)::numeric, 1) AS roas_d180_high_pct
FROM true_paid_cells t
INNER JOIN filtered_cohort_cell fc
    ON t.country = fc.country
   AND t.platform = fc.platform
   AND t.network = fc.network
ORDER BY t.paid_spend DESC, roas_d30_pct DESC NULLS LAST;


-- ============================================================================
-- STEP 11: September 1–28 Baseline Weekly Spend & Last Active Spend Date
-- Purpose:
--   Calculate each `true_paid_cells` cell's total spend during `2025-09-01`
--   through `2025-09-28` (28 days = 4 full weeks), divide by `4.0` to get
--   average weekly baseline spend, flag cells inactive during that window, and
--   capture the last date (`MAX(date)`) with spend > 0 across the full dataset.
-- Why:
--   Establishes the current weekly spend baseline for each cell and identifies
--   when stopped networks/cells ceased spending so budget recommendations
--   distinguish active vs. paused/stopped cells accurately.
-- ============================================================================
WITH ua_cell AS (
    SELECT
        country,
        platform,
        network,
        ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS total_paid_spend,
        SUM(COALESCE(installs_mmp, 0)) AS total_paid_mmp_installs,
        ROUND((
            SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0)
        )::numeric, 4) AS paid_cpi
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
true_paid_cells AS (
    SELECT
        country,
        platform,
        network,
        paid_cpi
    FROM ua_cell
    WHERE COALESCE(total_paid_spend, 0) > 0
),
sep_baseline AS (
    SELECT
        country,
        platform,
        network,
        ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS sep_1_to_28_spend,
-- 28 days = 4 weeks -> average weekly spend over Sep 1–28
        ROUND((SUM(COALESCE(cost, 0)) / 4.0)::numeric, 2) AS avg_weekly_spend_sep
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
      AND date BETWEEN DATE '2025-09-01' AND DATE '2025-09-28'
    GROUP BY 1, 2, 3
),
last_spend_dt AS (
    SELECT
        country,
        platform,
        network,
        MAX(date) FILTER (WHERE COALESCE(cost, 0) > 0) AS last_active_spend_date
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
)
SELECT
    t.country,
    t.platform,
    t.network,
    t.paid_cpi,
    COALESCE(s.sep_1_to_28_spend, 0.00) AS sep_1_to_28_spend,
    COALESCE(s.avg_weekly_spend_sep, 0.00) AS avg_weekly_spend_sep,
    CASE
        WHEN COALESCE(s.sep_1_to_28_spend, 0) = 0 THEN 'Stopped / Inactive in Sep 1–28'
        ELSE 'Active in Sep 1–28'
    END AS sep_status,
    l.last_active_spend_date
FROM true_paid_cells t
LEFT JOIN sep_baseline s
    ON t.country = s.country
   AND t.platform = s.platform
   AND t.network = s.network
LEFT JOIN last_spend_dt l
    ON t.country = l.country
   AND t.platform = l.platform
   AND t.network = l.network
ORDER BY avg_weekly_spend_sep DESC, t.paid_cpi ASC;



-- ============================================================================
-- STEP 12 (Step B1): Learn Multipliers & Backtest Accuracy on Mature Cohorts
-- ============================================================================

------Model A to A Bact Testing
WITH mature_curve AS (
    -- Sum cumulative revenue across cohorts that have had at least 180 days
    -- (installed <= 2025-04-01) so D30, D120, and D180 are measured cleanly
    -- without immature zero-padded tails dragging the ratios down.
    SELECT
        SUM(total_rev_d7)        AS rev_d7,
        SUM(total_rev_d30)       AS rev_d30,
        SUM(total_rev_d60_low)   AS rev_d60_low,
        SUM(total_rev_d60_high)  AS rev_d60_high,
        SUM(total_rev_d90_low)   AS rev_d90_low,
        SUM(total_rev_d90_high)  AS rev_d90_high,
        SUM(total_rev_d120_low)  AS rev_d120_low,
        SUM(total_rev_d120_high) AS rev_d120_high,
        SUM(total_rev_d180_low)  AS rev_d180_low,
        SUM(total_rev_d180_high) AS rev_d180_high
    FROM vw_game_a_scaled
    WHERE install_date <= DATE '2025-04-01'
      -- Keep strictly paid acquisition channels (exclude organic/unattributed/search)
      AND network NOT IN ('Organic', 'Unattributed', 'Store-Search')
),
params AS (
    -- Convert mature cumulative revenue sums into step-to-step growth multipliers.
    -- Values > 1.0 indicate cumulative revenue keeps growing over time.
    SELECT
        (rev_d30 / NULLIF(rev_d7, 0))           AS m_7_30,
        (rev_d60_low / NULLIF(rev_d30, 0))     AS m_30_60_low,
        (rev_d60_high / NULLIF(rev_d30, 0))    AS m_30_60_high,
        (rev_d90_low / NULLIF(rev_d60_low, 0))     AS m_60_90_low,
        (rev_d90_high / NULLIF(rev_d60_high, 0))    AS m_60_90_high,
        (rev_d120_low / NULLIF(rev_d90_low, 0))     AS m_90_120_low,
        (rev_d120_high / NULLIF(rev_d90_high, 0))    AS m_90_120_high,
        (rev_d180_low / NULLIF(rev_d120_low, 0))   AS m_120_180_low,
        (rev_d180_high / NULLIF(rev_d120_high, 0)) AS m_120_180_high,
        -- Unobserved 185-day tail (D180 -> D365): straight-line scaling would be
        -- 185 / 60 = 3.083x the 60-day D120->D180 gain. We apply decaying tail weights
        -- (1.25 low / 1.75 high) to the positive 60-day growth gain g = ratio - 1.
        1.0 + 1.25 * GREATEST((rev_d180_low / NULLIF(rev_d120_low, 0)) - 1.0, 0.0)   AS m_180_365_low,
        1.0 + 1.75 * GREATEST((rev_d180_high / NULLIF(rev_d120_high, 0)) - 1.0, 0.0) AS m_180_365_high
    FROM mature_curve
),
backtest AS (
    -- Check model accuracy where actual outcomes are already known:
    -- 100% = exact match between predicted revenue and actual observed revenue.
    SELECT
        -- Step-up check from D7 to D30 on cohorts mature through D30 (<= 2025-08-29)
        ROUND((
            SUM(c.total_rev_d7 * p.m_7_30) FILTER (WHERE c.install_date <= DATE '2025-08-29')
            / NULLIF(SUM(c.total_rev_d30) FILTER (WHERE c.install_date <= DATE '2025-08-29'), 0) * 100
        )::numeric, 1) AS backtest_d30_from_d7_pct,
        -- D60 backtest (_low & _high) on cohorts mature through D60 (<= 2025-06-30)
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_low) FILTER (WHERE c.install_date <= DATE '2025-07-30')
            / NULLIF(SUM(c.total_rev_d60_low) FILTER (WHERE c.install_date <= DATE '2025-07-30'), 0) * 100
        )::numeric, 1) AS backtest_d60_low_pred_vs_actual_pct,
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_high) FILTER (WHERE c.install_date <= DATE '2025-07-30')
            / NULLIF(SUM(c.total_rev_d60_high) FILTER (WHERE c.install_date <= DATE '2025-07-30'), 0) * 100
        )::numeric, 1) AS backtest_d60_high_pred_vs_actual_pct,
        -- D90 backtest (_low & _high) on cohorts mature through D90 (<= 2025-06-30)
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_low * p.m_60_90_low) FILTER (WHERE c.install_date <= DATE '2025-06-30')
            / NULLIF(SUM(c.total_rev_d90_low) FILTER (WHERE c.install_date <= DATE '2025-06-30'), 0) * 100
        )::numeric, 1) AS backtest_d90_low_pred_vs_actual_pct,
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_high * p.m_60_90_high) FILTER (WHERE c.install_date <= DATE '2025-06-30')
            / NULLIF(SUM(c.total_rev_d90_high) FILTER (WHERE c.install_date <= DATE '2025-06-30'), 0) * 100
        )::numeric, 1) AS backtest_d90_high_pred_vs_actual_pct,
        -- D120 backtest (_low & _high) on cohorts mature through D120 (<= 2025-05-31)
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low) FILTER (WHERE c.install_date <= DATE '2025-05-31')
            / NULLIF(SUM(c.total_rev_d120_low) FILTER (WHERE c.install_date <= DATE '2025-05-31'), 0) * 100
        )::numeric, 1) AS backtest_d120_low_pred_vs_actual_pct,
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high) FILTER (WHERE c.install_date <= DATE '2025-05-31')
            / NULLIF(SUM(c.total_rev_d120_high) FILTER (WHERE c.install_date <= DATE '2025-05-31'), 0) * 100
        )::numeric, 1) AS backtest_d120_high_pred_vs_actual_pct,
        -- D180 backtest (_low & _high) on cohorts mature through D180 (<= 2025-04-01)
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low * p.m_120_180_low) FILTER (WHERE c.install_date <= DATE '2025-04-01')
            / NULLIF(SUM(c.total_rev_d180_low) FILTER (WHERE c.install_date <= DATE '2025-04-01'), 0) * 100
        )::numeric, 1) AS backtest_d180_low_pred_vs_actual_pct,
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high * p.m_120_180_high) FILTER (WHERE c.install_date <= DATE '2025-04-01')
            / NULLIF(SUM(c.total_rev_d180_high) FILTER (WHERE c.install_date <= DATE '2025-04-01'), 0) * 100
        )::numeric, 1) AS backtest_d180_high_pred_vs_actual_pct
    FROM vw_game_a_scaled c
    CROSS JOIN params p
    WHERE c.network NOT IN ('Organic', 'Unattributed', 'Store-Search')
)
SELECT * FROM backtest;


------Model A to B Back Testing
WITH mature_curve AS (
    -- Sum cumulative revenue across cohorts that have had at least 180 days
    -- (installed <= 2025-04-01) so D30, D120, and D180 are measured cleanly
    -- without immature zero-padded tails dragging the ratios down.
    SELECT
        SUM(total_rev_d7)        AS rev_d7,
        SUM(total_rev_d30)       AS rev_d30,
        SUM(total_rev_d60_low)   AS rev_d60_low,
        SUM(total_rev_d60_high)  AS rev_d60_high,
        SUM(total_rev_d90_low)   AS rev_d90_low,
        SUM(total_rev_d90_high)  AS rev_d90_high,
        SUM(total_rev_d120_low)  AS rev_d120_low,
        SUM(total_rev_d120_high) AS rev_d120_high,
        SUM(total_rev_d180_low)  AS rev_d180_low,
        SUM(total_rev_d180_high) AS rev_d180_high
    FROM vw_game_a_scaled
    WHERE install_date <= DATE '2025-04-01'
      -- Keep strictly paid acquisition channels (exclude organic/unattributed/search)
      AND network NOT IN ('Organic', 'Unattributed', 'Store-Search')
),
params AS (
    -- Convert mature cumulative revenue sums into step-to-step growth multipliers.
    -- Values > 1.0 indicate cumulative revenue keeps growing over time.
    SELECT
        (rev_d30 / NULLIF(rev_d7, 0))           AS m_7_30,
        (rev_d60_low / NULLIF(rev_d30, 0))     AS m_30_60_low,
        (rev_d60_high / NULLIF(rev_d30, 0))    AS m_30_60_high,
        (rev_d90_low / NULLIF(rev_d60_low, 0))     AS m_60_90_low,
        (rev_d90_high / NULLIF(rev_d60_high, 0))    AS m_60_90_high,
        (rev_d120_low / NULLIF(rev_d90_low, 0))     AS m_90_120_low,
        (rev_d120_high / NULLIF(rev_d90_high, 0))    AS m_90_120_high,
        (rev_d180_low / NULLIF(rev_d120_low, 0))   AS m_120_180_low,
        (rev_d180_high / NULLIF(rev_d120_high, 0)) AS m_120_180_high,
        -- Unobserved 185-day tail (D180 -> D365): straight-line scaling would be
        -- 185 / 60 = 3.083x the 60-day D120->D180 gain. We apply decaying tail weights
        -- (1.25 low / 1.75 high) to the positive 60-day growth gain g = ratio - 1.
        1.0 + 1.25 * GREATEST((rev_d180_low / NULLIF(rev_d120_low, 0)) - 1.0, 0.0)   AS m_180_365_low,
        1.0 + 1.75 * GREATEST((rev_d180_high / NULLIF(rev_d120_high, 0)) - 1.0, 0.0) AS m_180_365_high
    FROM mature_curve
),
backtest AS (
    -- Check model accuracy where actual outcomes are already known:
    -- 100% = exact match between predicted revenue and actual observed revenue.
    SELECT
        -- Step-up check from D7 to D30 on cohorts mature through D30 (<= 2025-08-29)
        ROUND((
            SUM(c.total_rev_d7 * p.m_7_30) FILTER (WHERE c.install_date <= DATE '2025-08-29')
            / NULLIF(SUM(c.total_rev_d30) FILTER (WHERE c.install_date <= DATE '2025-08-29'), 0) * 100
        )::numeric, 1) AS backtest_d30_from_d7_pct,
        -- D60 backtest (_low & _high) on cohorts mature through D60 (<= 2025-06-30)
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_low) FILTER (WHERE c.install_date <= DATE '2025-07-30')
            / NULLIF(SUM(c.total_rev_d60_low) FILTER (WHERE c.install_date <= DATE '2025-07-30'), 0) * 100
        )::numeric, 1) AS backtest_d60_low_pred_vs_actual_pct,
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_high) FILTER (WHERE c.install_date <= DATE '2025-07-30')
            / NULLIF(SUM(c.total_rev_d60_high) FILTER (WHERE c.install_date <= DATE '2025-07-30'), 0) * 100
        )::numeric, 1) AS backtest_d60_high_pred_vs_actual_pct,
        -- D90 backtest (_low & _high) on cohorts mature through D90 (<= 2025-06-30)
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_low * p.m_60_90_low) FILTER (WHERE c.install_date <= DATE '2025-06-30')
            / NULLIF(SUM(c.total_rev_d90_low) FILTER (WHERE c.install_date <= DATE '2025-06-30'), 0) * 100
        )::numeric, 1) AS backtest_d90_low_pred_vs_actual_pct,
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_high * p.m_60_90_high) FILTER (WHERE c.install_date <= DATE '2025-06-30')
            / NULLIF(SUM(c.total_rev_d90_high) FILTER (WHERE c.install_date <= DATE '2025-06-30'), 0) * 100
        )::numeric, 1) AS backtest_d90_high_pred_vs_actual_pct,
        -- D120 backtest (_low & _high) on cohorts mature through D120 (<= 2025-05-31)
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low) FILTER (WHERE c.install_date <= DATE '2025-05-31')
            / NULLIF(SUM(c.total_rev_d120_low) FILTER (WHERE c.install_date <= DATE '2025-05-31'), 0) * 100
        )::numeric, 1) AS backtest_d120_low_pred_vs_actual_pct,
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high) FILTER (WHERE c.install_date <= DATE '2025-05-31')
            / NULLIF(SUM(c.total_rev_d120_high) FILTER (WHERE c.install_date <= DATE '2025-05-31'), 0) * 100
        )::numeric, 1) AS backtest_d120_high_pred_vs_actual_pct,
        -- D180 backtest (_low & _high) on cohorts mature through D180 (<= 2025-04-01)
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low * p.m_120_180_low) FILTER (WHERE c.install_date <= DATE '2025-04-01')
            / NULLIF(SUM(c.total_rev_d180_low) FILTER (WHERE c.install_date <= DATE '2025-04-01'), 0) * 100
        )::numeric, 1) AS backtest_d180_low_pred_vs_actual_pct,
        ROUND((
            SUM(c.total_rev_d30 * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high * p.m_120_180_high) FILTER (WHERE c.install_date <= DATE '2025-04-01')
            / NULLIF(SUM(c.total_rev_d180_high) FILTER (WHERE c.install_date <= DATE '2025-04-01'), 0) * 100
        )::numeric, 1) AS backtest_d180_high_pred_vs_actual_pct
    FROM vw_game_b_scaled c
    CROSS JOIN params p
    WHERE c.network NOT IN ('Organic', 'Unattributed', 'Store-Search')
)
SELECT * FROM backtest;

-- ============================================================================
-- STEP 13: Permanent View — vw_game_a_cohort_projected
-- Blends observed actual revenue (for mature cohorts) with multiplier-based
-- projections (for younger cohorts) so downstream queries can reuse one view.
-- ============================================================================

CREATE OR REPLACE VIEW vw_game_a_cohort_projected AS
WITH mature_curve AS (
    -- Learn baseline multipliers strictly from cohorts with full 180-day history
    SELECT
        SUM(total_rev_d7)        AS rev_d7,
        SUM(total_rev_d30)       AS rev_d30,
        SUM(total_rev_d60_low)   AS rev_d60_low,
        SUM(total_rev_d60_high)  AS rev_d60_high,
        SUM(total_rev_d90_low)   AS rev_d90_low,
        SUM(total_rev_d90_high)  AS rev_d90_high,
        SUM(total_rev_d120_low)  AS rev_d120_low,
        SUM(total_rev_d120_high) AS rev_d120_high,
        SUM(total_rev_d180_low)  AS rev_d180_low,
        SUM(total_rev_d180_high) AS rev_d180_high
    FROM vw_game_a_scaled
    WHERE install_date <= DATE '2025-04-01'
      AND network NOT IN ('Organic', 'Unattributed', 'Store-Search')
),
params AS (
    -- Convert mature cumulative revenue sums into step-to-step growth multipliers.
    -- Values > 1.0 indicate cumulative revenue keeps growing over time.
    SELECT
        (rev_d30 / NULLIF(rev_d7, 0))              AS m_7_30,
        (rev_d60_low / NULLIF(rev_d30, 0))        AS m_30_60_low,
        (rev_d60_high / NULLIF(rev_d30, 0))       AS m_30_60_high,
        (rev_d90_low / NULLIF(rev_d60_low, 0))    AS m_60_90_low,
        (rev_d90_high / NULLIF(rev_d60_high, 0))  AS m_60_90_high,
        (rev_d120_low / NULLIF(rev_d90_low, 0))    AS m_90_120_low,
        (rev_d120_high / NULLIF(rev_d90_high, 0))  AS m_90_120_high,
        (rev_d180_low / NULLIF(rev_d120_low, 0))    AS m_120_180_low,
        (rev_d180_high / NULLIF(rev_d120_high, 0))  AS m_120_180_high,
        -- Unobserved 185-day tail (D180 -> D365): straight-line scaling would be
        -- 185 / 60 = 3.083x the 60-day D120->D180 gain. We apply decaying tail weights
        -- (1.25 low / 1.75 high) to the positive 60-day growth gain g = ratio - 1.
        1.0 + 1.25 * GREATEST((rev_d180_low / NULLIF(rev_d120_low, 0)) - 1.0, 0.0)   AS m_180_365_low,
        1.0 + 1.75 * GREATEST((rev_d180_high / NULLIF(rev_d120_high, 0)) - 1.0, 0.0) AS m_180_365_high
    FROM mature_curve
)
SELECT
    c.install_date,
    c.country,
    c.platform,
    c.network,
    c.installs,
    COALESCE(c.total_rev_d7, 0)  AS rev_d7_obs,
    COALESCE(c.total_rev_d30, 0) AS rev_d30_obs,
    -- Effective D30: keep actual D30 if mature (<= 2025-08-29); otherwise anchor
    -- on observed D7 (earliest all-source total revenue column) and scale by m_7_30
    CASE
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0)
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30
    END AS proj_rev_d30,
    -- Projected D60 (low / high)
    CASE
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_low, 0)
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_low
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_low
    END AS proj_rev_d60_low,
    CASE
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_high, 0)
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_high
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_high
    END AS proj_rev_d60_high,
    -- Projected D90 (low / high)
    CASE
        WHEN c.install_date <= DATE '2025-06-30' THEN COALESCE(c.total_rev_d90_low, 0)
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_low, 0) * p.m_60_90_low
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_low * p.m_60_90_low
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_low * p.m_60_90_low
    END AS proj_rev_d90_low,
    CASE
        WHEN c.install_date <= DATE '2025-06-30' THEN COALESCE(c.total_rev_d90_high, 0)
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_high, 0) * p.m_60_90_high
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_high * p.m_60_90_high
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_high * p.m_60_90_high
    END AS proj_rev_d90_high,
    -- Projected D120 (low / high): keep observed D120 if mature (<= 2025-05-31);
    -- otherwise step forward through D90 -> D60 -> D30 -> D7
    CASE
        WHEN c.install_date <= DATE '2025-05-31' THEN COALESCE(c.total_rev_d120_low, 0)
        WHEN c.install_date <= DATE '2025-06-30' THEN COALESCE(c.total_rev_d90_low, 0) * p.m_90_120_low
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_low, 0) * p.m_60_90_low * p.m_90_120_low
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low
    END AS proj_rev_d120_low,
    CASE
        WHEN c.install_date <= DATE '2025-05-31' THEN COALESCE(c.total_rev_d120_high, 0)
        WHEN c.install_date <= DATE '2025-06-30' THEN COALESCE(c.total_rev_d90_high, 0) * p.m_90_120_high
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_high, 0) * p.m_60_90_high * p.m_90_120_high
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high
    END AS proj_rev_d120_high,
    -- Projected D180 (low / high): keep observed D180 if <= 2025-04-01; else step
    -- forward from the latest reliable window available for that cohort's age
    CASE
        WHEN c.install_date <= DATE '2025-04-01' THEN COALESCE(c.total_rev_d180_low, 0)
        WHEN c.install_date <= DATE '2025-05-31' THEN COALESCE(c.total_rev_d120_low, 0) * p.m_120_180_low
        WHEN c.install_date <= DATE '2025-06-30' THEN COALESCE(c.total_rev_d90_low, 0) * p.m_90_120_low * p.m_120_180_low
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_low, 0) * p.m_60_90_low * p.m_90_120_low * p.m_120_180_low
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low * p.m_120_180_low
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low * p.m_120_180_low
    END AS proj_rev_d180_low,
    CASE
        WHEN c.install_date <= DATE '2025-04-01' THEN COALESCE(c.total_rev_d180_high, 0)
        WHEN c.install_date <= DATE '2025-05-31' THEN COALESCE(c.total_rev_d120_high, 0) * p.m_120_180_high
        WHEN c.install_date <= DATE '2025-06-30' THEN COALESCE(c.total_rev_d90_high, 0) * p.m_90_120_high * p.m_120_180_high
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_high, 0) * p.m_60_90_high * p.m_90_120_high * p.m_120_180_high
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high * p.m_120_180_high
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high * p.m_120_180_high
    END AS proj_rev_d180_high,
    -- Projected 1-Year (D365) (low / high): extends D180 into Day 365 using the
    -- decaying post-D180 tail factor (m_180_365_low / m_180_365_high)
    CASE
        WHEN c.install_date <= DATE '2025-04-01' THEN COALESCE(c.total_rev_d180_low, 0) * p.m_180_365_low
        WHEN c.install_date <= DATE '2025-05-31' THEN COALESCE(c.total_rev_d120_low, 0) * p.m_120_180_low * p.m_180_365_low
        WHEN c.install_date <= DATE '2025-06-30' THEN COALESCE(c.total_rev_d90_low, 0) * p.m_90_120_low * p.m_120_180_low * p.m_180_365_low
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_low, 0) * p.m_60_90_low * p.m_90_120_low * p.m_120_180_low * p.m_180_365_low
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low * p.m_120_180_low * p.m_180_365_low
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_low * p.m_60_90_low * p.m_90_120_low * p.m_120_180_low * p.m_180_365_low
    END AS proj_rev_d365_low,
    CASE
        WHEN c.install_date <= DATE '2025-04-01' THEN COALESCE(c.total_rev_d180_high, 0) * p.m_180_365_high
        WHEN c.install_date <= DATE '2025-05-31' THEN COALESCE(c.total_rev_d120_high, 0) * p.m_120_180_high * p.m_180_365_high
        WHEN c.install_date <= DATE '2025-06-30' THEN COALESCE(c.total_rev_d90_high, 0) * p.m_90_120_high * p.m_120_180_high * p.m_180_365_high
        WHEN c.install_date <= DATE '2025-07-30' THEN COALESCE(c.total_rev_d60_high, 0) * p.m_60_90_high * p.m_90_120_high * p.m_120_180_high * p.m_180_365_high
        WHEN c.install_date <= DATE '2025-08-29' THEN COALESCE(c.total_rev_d30, 0) * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high * p.m_120_180_high * p.m_180_365_high
        ELSE COALESCE(c.total_rev_d7, 0) * p.m_7_30 * p.m_30_60_high * p.m_60_90_high * p.m_90_120_high * p.m_120_180_high * p.m_180_365_high
    END AS proj_rev_d365_high
FROM vw_game_a_scaled c
CROSS JOIN params p
WHERE c.network NOT IN ('Organic', 'Unattributed', 'Store-Search');



-- ============================================================================
-- STEP 14: Game A Predictions — Exact Grain + (Network x Platform) + Platform
-- Outputs D120 ROAS ranges, 1-Year LTV ranges, and 1-Year ROAS ranges.
-- ============================================================================
WITH ua_cell AS (
    SELECT
        country,
        platform,
        network,
        SUM(COALESCE(cost, 0))         AS total_spend,
        SUM(COALESCE(installs_mmp, 0)) AS total_mmp_installs,
        (SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0)) AS paid_cpi
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
true_paid_cells AS (
    SELECT *
    FROM ua_cell
    WHERE COALESCE(total_spend, 0) > 0
      AND COALESCE(paid_cpi, 0) > 0
),
cohort_with_cpi AS (
    SELECT
        cp.network,
        cp.platform,
        cp.country,
        cp.installs,
        t.total_spend,
        cp.proj_rev_d120_low,
        cp.proj_rev_d120_high,
        cp.proj_rev_d365_low,
        cp.proj_rev_d365_high,
        t.paid_cpi
    FROM vw_game_a_cohort_projected cp
    INNER JOIN true_paid_cells t
        ON cp.country  = t.country
       AND cp.platform = t.platform
       AND cp.network  = t.network
),
-- Collapse each cell once so rolling up over GROUPING SETS sums each cell's spend once
per_cell_summary AS (
    SELECT
        network,
        platform,
        country,
        MAX(total_spend)        AS cell_spend,
        SUM(installs)           AS installs,
        SUM(paid_cpi * installs) AS weighted_cpi_num,
        SUM(proj_rev_d120_low)  AS proj_rev_d120_low,
        SUM(proj_rev_d120_high) AS proj_rev_d120_high,
        SUM(proj_rev_d365_low)  AS proj_rev_d365_low,
        SUM(proj_rev_d365_high) AS proj_rev_d365_high
    FROM cohort_with_cpi
    GROUP BY 1, 2, 3
),
aggregated AS (
    SELECT
        CASE
            WHEN GROUPING(network, platform, country) = 0 THEN 'cell'
            WHEN GROUPING(network, platform) = 0 AND GROUPING(country) = 1 THEN 'net_plat_total'
            WHEN GROUPING(platform) = 0 AND GROUPING(network, country) = 3 THEN 'platform_total'
            ELSE 'grand_total'
        END AS row_type,
        COALESCE(network, 'ALL_NETWORKS')   AS network,
        COALESCE(platform, 'ALL_PLATFORMS') AS platform,
        COALESCE(country, 'ALL_COUNTRIES')  AS country,
        ROUND(SUM(cell_spend)::numeric, 2) AS total_spend,
        SUM(installs) AS total_installs,
        ROUND((
            SUM(weighted_cpi_num) / NULLIF(SUM(installs), 0)
        )::numeric, 4) AS weighted_cpi,
        ROUND((SUM(proj_rev_d120_low) / NULLIF(SUM(installs), 0))::numeric, 3)  AS ltv_d120_low,
        ROUND((SUM(proj_rev_d120_high) / NULLIF(SUM(installs), 0))::numeric, 3) AS ltv_d120_high,
        ROUND((SUM(proj_rev_d365_low) / NULLIF(SUM(installs), 0))::numeric, 3)  AS ltv_1yr_low,
        ROUND((SUM(proj_rev_d365_high) / NULLIF(SUM(installs), 0))::numeric, 3) AS ltv_1yr_high,
        ROUND((
            (SUM(proj_rev_d120_low) / NULLIF(SUM(installs), 0))
            / NULLIF((SUM(weighted_cpi_num) / NULLIF(SUM(installs), 0)), 0) * 100
        )::numeric, 1) AS roas_d120_low_pct,
        ROUND((
            (SUM(proj_rev_d120_high) / NULLIF(SUM(installs), 0))
            / NULLIF((SUM(weighted_cpi_num) / NULLIF(SUM(installs), 0)), 0) * 100
        )::numeric, 1) AS roas_d120_high_pct,
        ROUND((
            (SUM(proj_rev_d365_low) / NULLIF(SUM(installs), 0))
            / NULLIF((SUM(weighted_cpi_num) / NULLIF(SUM(installs), 0)), 0) * 100
        )::numeric, 1) AS roas_1yr_low_pct,
        ROUND((
            (SUM(proj_rev_d365_high) / NULLIF(SUM(installs), 0))
            / NULLIF((SUM(weighted_cpi_num) / NULLIF(SUM(installs), 0)), 0) * 100
        )::numeric, 1) AS roas_1yr_high_pct
    FROM per_cell_summary
    GROUP BY GROUPING SETS (
        (network, platform, country),
        (network, platform),
        (platform),
        ()
    )
)
SELECT *
FROM aggregated
WHERE row_type IN ('cell', 'net_plat_total', 'platform_total')
ORDER BY
    CASE row_type
        WHEN 'cell' THEN 1
        WHEN 'net_plat_total' THEN 2
        WHEN 'platform_total' THEN 3
    END,
    network,
    platform,
    country;
        
        
        
-- ============================================================================
-- STEP 15: Holdout Predictions Table (Template_predictions.csv, P1-P8)
-- Why: Computes ROAS D30 (installs 2025-09-01 to 2025-09-14) and ROAS D60
--      (installs 2025-08-04 to 2025-08-17) across 8 Game A holdout slices
--      (P1-P8) on true_paid_cells (spend > 0 and paid_cpi > 0) using
--      install-weighted CPI across matching rows (crucial for multi-country P2).
-- ============================================================================
        
WITH ua_cell AS (
    -- Aggregate paid spend and MMP installs at the exact network x platform x country cell
    SELECT
        country,
        platform,
        network,
        SUM(COALESCE(cost, 0))         AS total_spend,
        SUM(COALESCE(installs_mmp, 0)) AS total_mmp_installs,
        (SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0)) AS paid_cpi
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
true_paid_cells AS (
    -- Keep only paid cells with positive spend and valid positive CPI
    SELECT *
    FROM ua_cell
    WHERE COALESCE(total_spend, 0) > 0
      AND COALESCE(paid_cpi, 0) > 0
),
cohort_with_cpi AS (
    -- Attach each cell's baseline paid CPI to projected cohort revenues
    -- (INNER JOIN ensures only true paid cells are included)
    SELECT
        cp.install_date,
        cp.network,
        cp.platform,
        cp.country,
        cp.installs,
        cp.proj_rev_d30,
        cp.proj_rev_d60_low,
        cp.proj_rev_d60_high,
        t.paid_cpi
    FROM vw_game_a_cohort_projected cp
    INNER JOIN true_paid_cells t
        ON cp.country  = t.country
       AND cp.platform = t.platform
       AND cp.network  = t.network
),
pred_defs AS (
    SELECT 'P1' AS id, 'Net-A, Android, United States' AS cell, 'ROAS D30' AS metric,
           DATE '2025-09-01' AS install_from, DATE '2025-09-14' AS install_to,
           'net-a' AS net_key, 'android' AS plat_key, 'US_ONLY' AS ctry_mode
    UNION ALL SELECT 'P2', 'Net-A, Android, all countries except United States', 'ROAS D30',
           DATE '2025-09-01', DATE '2025-09-14', 'net-a', 'android', 'EX_US'
    UNION ALL SELECT 'P3', 'Net-B, Android, United States', 'ROAS D30',
           DATE '2025-09-01', DATE '2025-09-14', 'net-b', 'android', 'US_ONLY'
    UNION ALL SELECT 'P4', 'Net-B, iOS, United States', 'ROAS D30',
           DATE '2025-09-01', DATE '2025-09-14', 'net-b', 'ios', 'US_ONLY'
    UNION ALL SELECT 'P5', 'Net-C, Android, United States', 'ROAS D30',
           DATE '2025-09-01', DATE '2025-09-14', 'net-c', 'android', 'US_ONLY'
    UNION ALL SELECT 'P6', 'Net-D, Android, United States', 'ROAS D30',
           DATE '2025-09-01', DATE '2025-09-14', 'net-d', 'android', 'US_ONLY'
    UNION ALL SELECT 'P7', 'Net-A, Android, United States', 'ROAS D60',
           DATE '2025-08-04', DATE '2025-08-17', 'net-a', 'android', 'US_ONLY'
    UNION ALL SELECT 'P8', 'Net-D, Android, United States', 'ROAS D60',
           DATE '2025-08-04', DATE '2025-08-17', 'net-d', 'android', 'US_ONLY'
),
scored AS (
    SELECT
        d.id,
        d.cell,
        d.metric,
        TO_CHAR(d.install_from, 'FMMM/FMDD/YYYY') AS install_from,
        TO_CHAR(d.install_to, 'FMMM/FMDD/YYYY')   AS install_to,
        SUM(c.installs) AS total_installs,
        CASE
            WHEN d.metric = 'ROAS D30' THEN
                ROUND((
                    (SUM(c.proj_rev_d30) / NULLIF(SUM(c.installs), 0))
                    / NULLIF((SUM(c.paid_cpi * c.installs) / NULLIF(SUM(c.installs), 0)), 0) * 100
                )::numeric, 1)
            ELSE
                ROUND((
                    (SUM(c.proj_rev_d60_low) / NULLIF(SUM(c.installs), 0))
                    / NULLIF((SUM(c.paid_cpi * c.installs) / NULLIF(SUM(c.installs), 0)), 0) * 100
                )::numeric, 1)
        END AS roas_low_pct,
        CASE
            WHEN d.metric = 'ROAS D30' THEN
                ROUND((
                    (SUM(c.proj_rev_d30) / NULLIF(SUM(c.installs), 0))
                    / NULLIF((SUM(c.paid_cpi * c.installs) / NULLIF(SUM(c.installs), 0)), 0) * 100
                )::numeric, 1)
            ELSE
                ROUND((
                    (SUM(c.proj_rev_d60_high) / NULLIF(SUM(c.installs), 0))
                    / NULLIF((SUM(c.paid_cpi * c.installs) / NULLIF(SUM(c.installs), 0)), 0) * 100
                )::numeric, 1)
        END AS roas_high_pct
    FROM pred_defs d
    INNER JOIN cohort_with_cpi c
        ON TRIM(LOWER(c.network)) = d.net_key
       AND (
           TRIM(LOWER(c.platform)) = d.plat_key
           OR (d.plat_key = 'ios' AND TRIM(LOWER(c.platform)) = 'iphone')
       )
       AND c.install_date BETWEEN d.install_from AND d.install_to
       AND (
           (d.ctry_mode = 'US_ONLY' AND TRIM(LOWER(c.country)) IN ('united states', 'us'))
           OR
           (d.ctry_mode = 'EX_US'   AND TRIM(LOWER(c.country)) NOT IN ('united states', 'us'))
       )
    GROUP BY d.id, d.cell, d.metric, d.install_from, d.install_to
)
SELECT
    id,
    cell,
    metric,
    install_from,
    install_to,
    roas_low_pct  AS roas_low,
    roas_high_pct AS roas_high,
    ROUND(((roas_low_pct + roas_high_pct) / 2.0)::numeric, 1) AS your_prediction,
    ROUND((roas_low_pct * 0.85)::numeric, 1)  AS low_80,
    ROUND((roas_high_pct * 1.15)::numeric, 1) AS high_80,
    CASE
        WHEN metric = 'ROAS D30' THEN 'From vw_game_a_cohort_projected (proj_rev_d30) & true_paid_cells CPI'
        ELSE 'From vw_game_a_cohort_projected (proj_rev_d60_low/high) & true_paid_cells CPI'
    END AS method_note
FROM scored
ORDER BY id;

-----------Q2 Queries

-- ============================================================================
-- STEP 16 (Q2): September Baseline Extraction for Q4 Budget Solver
-- Why: Extracts Sep 1-28 (2025-09-01 to 2025-09-28) baseline spend, CPI, CPM,
--      Sep cohort projected ROAS (D120 & 1-Yr low/high), and network elasticity
--      (k_val) across all true_paid_cells for the Excel GRG Nonlinear Solver.
-- ============================================================================

WITH baseline_sep AS (
    -- Average weekly spend over the 4 full weeks: 1-28 September 2025
    SELECT
        network,
        platform,
        country,
        SUM(installs_mmp) as installs,
        SUM(COALESCE(cost, 0)) / 4.0 AS baseline_weekly_spend,
        SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0) AS sep_cpi,
        (1000.0 * SUM(COALESCE(cost, 0))) / NULLIF(SUM(COALESCE(impressions_network_reported, 0)), 0) AS sep_cpm
    FROM a_game_ua_daily
    WHERE date BETWEEN DATE '2025-09-01' AND DATE '2025-09-28'
      AND network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
ua_cell AS (
    SELECT
        country,
        platform,
        network,
        ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS total_paid_spend,
        SUM(COALESCE(installs_mmp, 0)) AS total_paid_mmp_installs,
        ROUND((
            SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0)
        )::numeric, 4) AS overall_paid_cpi
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
true_paid_cells AS (
    SELECT
        country,
        platform,
        network,
        overall_paid_cpi
    FROM ua_cell
    WHERE COALESCE(total_paid_spend, 0) > 0
),
q1_roas AS (
    SELECT
        cp.network,
        cp.platform,
        cp.country,
        SUM(cp.proj_rev_d120_low) / NULLIF(SUM(cp.installs), 0) AS sep_ltv_d120_low,
        SUM(cp.proj_rev_d120_high) / NULLIF(SUM(cp.installs), 0) AS sep_ltv_d120_high,
        SUM(cp.proj_rev_d365_low) / NULLIF(SUM(cp.installs), 0) AS sep_ltv_1yr_low,
        SUM(cp.proj_rev_d365_high) / NULLIF(SUM(cp.installs), 0) AS sep_ltv_1yr_high
    FROM vw_game_a_cohort_projected cp
    WHERE install_date BETWEEN DATE '2025-09-01' AND DATE '2025-09-28'
    GROUP BY 1, 2, 3
)
	SELECT
	    u.network,
	    u.platform,
	    u.country,
	    ROUND(COALESCE(b.baseline_weekly_spend, 0)::numeric, 2) AS baseline_weekly_spend,
	    ROUND((COALESCE(b.baseline_weekly_spend, 0) * 12)::numeric, 2) AS baseline_12wk_spend,
	    ROUND(COALESCE(b.sep_cpi, 0)::numeric, 4) AS sep_baseline_cpi,
	    ROUND(COALESCE(b.sep_cpm, 0)::numeric, 4) AS sep_baseline_cpm,
	    ROUND((r.sep_ltv_d120_low / NULLIF(COALESCE(b.sep_cpi, 0), 0))::numeric, 4) AS sep_base_roas_d120_low,
	    ROUND((r.sep_ltv_d120_high / NULLIF(COALESCE(b.sep_cpi, 0), 0))::numeric, 4) AS sep_base_roas_d120_high,
	    ROUND((r.sep_ltv_1yr_low  / NULLIF(COALESCE(b.sep_cpi, 0), 0))::numeric, 4) AS sep_base_roas_1yr_low,
	    ROUND((r.sep_ltv_1yr_high  / NULLIF(COALESCE(b.sep_cpi, 0), 0))::numeric, 4) AS sep_base_roas_1yr_high,
	    CASE u.network
	        WHEN 'Net-A' THEN 0.35
	        WHEN 'Net-B' THEN 0.40
	        WHEN 'Net-C' THEN 0.45
	        WHEN 'Net-D' THEN 0.65
	    END AS k_val
	FROM true_paid_cells u
	LEFT JOIN baseline_sep b
	  ON u.network = b.network AND u.platform = b.platform AND u.country = b.country
	LEFT JOIN q1_roas r
	  ON u.network = r.network AND u.platform = r.platform AND u.country = r.country
	ORDER BY u.network, u.platform, baseline_weekly_spend desc
	
	
	

---------------------------Q3 Queries
	

-- ============================================================================
-- STEP 17 : UA vs. Creatives Daily Platform Reconciliation
-- Why: Reconciles platform-level MMP installs, network-reported installs, and
--      cost between a_game_ua_daily and a_game_creatives_daily via FULL OUTER
--      JOIN so no platform in either source is omitted.
-- ============================================================================

	
  WITH ua_plat AS (
    SELECT
        platform,
        SUM(COALESCE(installs_mmp, 0)) AS mmp_installs,
        SUM(COALESCE(installs_network_reported, 0)) AS net_reported_installs,
        ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS total_cost_ua
    FROM a_game_ua_daily
    GROUP BY 1
),
creative_plat AS (
    SELECT
        platform,
        SUM(COALESCE(installs_mmp, 0)) AS creative_installs,
        ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS total_cost_creatives
    FROM a_game_creatives_daily
    GROUP BY 1
)
SELECT
    COALESCE(u.platform, c.platform) AS platform,
    COALESCE(u.mmp_installs, 0) AS mmp_installs,
    COALESCE(u.net_reported_installs, 0) AS net_reported_installs,
    COALESCE(c.creative_installs, 0) AS creative_installs,
    (COALESCE(c.creative_installs, 0) - COALESCE(u.mmp_installs, 0)) AS diff_coh_minus_mmp,
    ROUND((
        (COALESCE(c.creative_installs, 0) - COALESCE(u.mmp_installs, 0))::numeric
        / NULLIF(u.mmp_installs, 0) * 100
    ), 1) AS pct_diff_coh_vs_mmp,
    COALESCE(u.total_cost_ua, 0) AS total_cost_ua,
    COALESCE(c.total_cost_creatives, 0) AS total_cost_creatives
FROM ua_plat u
FULL OUTER JOIN creative_plat c ON u.platform = c.platform
ORDER BY mmp_installs DESC;  


-- ============================================================================
-- STEP 18: Cohort vs. Creatives D30 Revenue & Install Check
-- Why: Compares platform-level installs, D30 IAP revenue, and D30 ad revenue
--      between a_game_cohorts and a_game_creatives_daily via FULL OUTER JOIN
--      to verify revenue consistency before creative-level modeling.
-- ============================================================================


  WITH cohort_plat AS (
    SELECT
        platform,
        SUM(COALESCE(installs, 0)) AS installs,
        ROUND(SUM(COALESCE(iap_rev_d30, 0))::numeric, 2) AS iap_rev_d30_cohort,
        ROUND(SUM(COALESCE(ad_rev_d30, 0))::numeric, 2) AS ad_rev_d30_cohort
    FROM a_game_cohorts
    GROUP BY 1
),
creative_plat AS (
    SELECT
        platform,
        SUM(COALESCE(installs_mmp, 0)) AS creative_installs,
        ROUND(SUM(COALESCE(iap_rev_d30, 0))::numeric, 2) AS iap_rev_d30_creative,
		ROUND(SUM(COALESCE(ad_rev_d30, 0))::numeric, 2) AS ad_rev_d30_creative
    FROM a_game_creatives_daily
    GROUP BY 1
)
SELECT
    COALESCE(u.platform, c.platform) AS platform,
    COALESCE(u.installs, 0) AS installs,
    COALESCE(c.creative_installs, 0) AS creative_installs,
	c.iap_rev_d30_creative, 
	u.iap_rev_d30_cohort,
	c.ad_rev_d30_creative,
	u.ad_rev_d30_cohort 
FROM cohort_plat u
FULL OUTER JOIN creative_plat c ON u.platform = c.platform
ORDER BY installs DESC;   


-- ============================================================================
-- STEP 19: Creative View & Cost/Impression Allocation
--                 (v_gamea_creatives_cleaned)
-- Why: Joins creative daily logs to a_game_creatives_catalog, filters to paid
--      networks (Net-A to Net-D) and valid non-placeholder creative_ids, and
--      allocates campaign-grain UA cost and impressions to each creative.
-- ============================================================================


CREATE OR REPLACE VIEW v_gamea_creatives_cleaned AS
WITH mapped_creatives AS (
    SELECT
        d.date,
        d.platform,
        d.country,
        d.network,
        d.campaign_id,
        d.creative_id,
        c.creative_type,
        SUM(COALESCE(d.installs_mmp, 0)) AS installs_mmp,
        SUM(COALESCE(d.cohort_installs, 0)) AS cohort_installs,
        SUM(COALESCE(d.ad_rev_d0, 0) + COALESCE(d.iap_rev_d0, 0)) AS rev_d0,
        SUM(COALESCE(d.ad_rev_d7, 0) + COALESCE(d.iap_rev_d7, 0)) AS rev_d7,
        SUM(COALESCE(d.ad_rev_d30, 0) + COALESCE(d.iap_rev_d30, 0)) AS rev_d30
    FROM a_game_creatives_daily d
    LEFT JOIN a_game_creatives_catalog c
        ON d.creative_id = c.creative_id
    WHERE d.network IN ('Net-A', 'Net-B', 'Net-C', 'Net-D')
      AND d.creative_id IS NOT NULL
      AND LOWER(TRIM(d.creative_id)) NOT IN ('', 'unknown', 'null', 'none')
    GROUP BY
        d.date,
        d.platform,
        d.country,
        d.network,
        d.campaign_id,
        d.creative_id,
        c.creative_type
),
ua_grain AS (
    SELECT
        date,
        platform,
        country,
        network,
        campaign_id,
        SUM(COALESCE(cost, 0)) AS ua_cost,
        SUM(COALESCE(impressions_network_reported, 0)) AS ua_impressions,
        SUM(COALESCE(installs_mmp, 0)) AS ua_installs
    FROM a_game_ua_daily
    GROUP BY
        date,
        platform,
        country,
        network,
        campaign_id
),
creatives_with_shares AS (
    SELECT
        m.*,
        u.ua_cost,
        u.ua_impressions,
        u.ua_installs,
        SUM(m.installs_mmp) OVER (
            PARTITION BY m.date, m.platform, m.country, m.network, m.campaign_id
        ) AS grain_mmp_installs,
        COUNT(*) OVER (
            PARTITION BY m.date, m.platform, m.country, m.network, m.campaign_id
        ) AS grain_creative_count
    FROM mapped_creatives m
    LEFT JOIN ua_grain u
        ON m.date = u.date
       AND m.platform = u.platform
       AND m.country = u.country
       AND m.network = u.network
       AND m.campaign_id = u.campaign_id
)
SELECT
    date,
    platform,
    country,
    network,
    campaign_id,
    creative_id,
    creative_type,
    installs_mmp,
    cohort_installs,
    rev_d0,
    rev_d7,
    rev_d30,
    ua_cost,
    ua_impressions,
    ua_installs,
    CASE
        WHEN grain_mmp_installs > 0 THEN installs_mmp::double precision / grain_mmp_installs
        WHEN grain_creative_count > 0 THEN 1.0 / grain_creative_count
        ELSE 0.0
    END AS install_split_share,
    COALESCE(ua_cost, 0) * CASE
        WHEN grain_mmp_installs > 0 THEN installs_mmp::double precision / grain_mmp_installs
        WHEN grain_creative_count > 0 THEN 1.0 / grain_creative_count
        ELSE 0.0
    END AS allocated_cost,
    COALESCE(ua_impressions, 0) * CASE
        WHEN grain_mmp_installs > 0 THEN installs_mmp::double precision / grain_mmp_installs
        WHEN grain_creative_count > 0 THEN 1.0 / grain_creative_count
        ELSE 0.0
    END AS allocated_impressions
FROM creatives_with_shares;


-- ============================================================================
-- STEP 20: Creative View Integrity & D7 Maturity Audit
-- Why: Audits v_gamea_creatives_cleaned by network and creative_type for data
--      quality anomalies and counts immature D7 rows (date > 2025-09-21).
-- ============================================================================

SELECT
    network,
    creative_type,
    COUNT(*) AS total_rows,
    SUM(CASE WHEN rev_d7 < rev_d0 OR rev_d30 < rev_d7 OR rev_d30 < rev_d0 THEN 1 ELSE 0 END) AS non_monotonic_rev_rows,
    SUM(CASE WHEN allocated_cost <= 0 AND installs_mmp > 0 THEN 1 ELSE 0 END) AS zero_cost_with_installs_rows,
    SUM(CASE WHEN allocated_cost > 0 AND allocated_impressions <= 0 THEN 1 ELSE 0 END) AS cost_without_impr_rows,
    SUM(CASE WHEN allocated_cost < 0 OR allocated_impressions < 0 OR installs_mmp < 0 OR rev_d0 < 0 OR rev_d7 < 0 OR rev_d30 < 0 THEN 1 ELSE 0 END) AS negative_value_rows,
    SUM(CASE WHEN date > DATE '2025-09-21' THEN 1 ELSE 0 END) AS immature_d7_rows
FROM v_gamea_creatives_cleaned
GROUP BY 1, 2
ORDER BY 1, total_rows DESC;


-- ============================================================================
-- STEP 21: Creative Format Performance & Network Spend Share
-- Why: Evaluates historical creative format performance across active spend rows
--      (allocated_cost > 0) to measure spend share, IPM, CPI, and mature D7
--      LTV/ROAS within each network.
-- ============================================================================

with creative_share as(
	SELECT
	    network,
	    creative_type,
	    ROUND(SUM(allocated_cost)::numeric, 2) AS total_spend,
	    ROUND(SUM(allocated_impressions)::numeric, 0) AS total_impressions,
	    SUM(installs_mmp) AS total_installs_mmp,
	    ROUND((1000.0 * SUM(installs_mmp) / NULLIF(SUM(allocated_impressions), 0))::numeric, 2) AS ipm,
	    ROUND((SUM(allocated_cost) / NULLIF(SUM(installs_mmp), 0))::numeric, 2) AS cpi,
	    ROUND((
	        SUM(CASE WHEN date <= DATE '2025-09-21' THEN rev_d7 ELSE 0 END) /
	        NULLIF(SUM(CASE WHEN date <= DATE '2025-09-21' THEN allocated_cost ELSE 0 END), 0)
	    )::numeric, 3) AS mature_d7_roas,
	    ROUND((
	        SUM(CASE WHEN date <= DATE '2025-09-21' THEN rev_d7 ELSE 0 END) /
	        NULLIF(SUM(CASE WHEN date <= DATE '2025-09-21' THEN installs_mmp ELSE 0 END), 0)
	    )::numeric, 2) AS mature_d7_ltv_per_install
	FROM v_gamea_creatives_cleaned
	WHERE allocated_cost > 0
	GROUP BY 1, 2
)       
SELECT
    ROUND((total_spend / NULLIF(SUM(total_spend) OVER (PARTITION BY network), 0))::numeric, 3) AS network_spend_share,
    *
FROM creative_share
ORDER BY network, total_spend DESC;


-- ============================================================================
-- STEP 22 (Q3.6): September Baseline Extraction for Q4 Impression & Creative Plan
-- Why: Re-extracts the Sep 1-28 (2025-09-01 to 2025-09-28) cell-level
--      baseline (weekly/12-wk spend, CPI, CPM, Sep cohort ROAS, and k_val)
--      across true_paid_cells so planned Q4 spend can be converted into Q4
--      impressions ((Planned Q4 Spend / sep_baseline_cpm) * 1000) and batch
--      creative counts in the Excel Q4 Creative Model.
-- ============================================================================

WITH baseline_sep AS (
    -- Average weekly spend over the 4 full weeks: 1-28 September 2025
    SELECT
        network,
        platform,
        country,
        SUM(installs_mmp) as installs,
        SUM(COALESCE(cost, 0)) / 4.0 AS baseline_weekly_spend,
        SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0) AS sep_cpi,
        (1000.0 * SUM(COALESCE(cost, 0))) / NULLIF(SUM(COALESCE(impressions_network_reported, 0)), 0) AS sep_cpm
    FROM a_game_ua_daily
    WHERE date BETWEEN DATE '2025-09-01' AND DATE '2025-09-28'
      AND network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
ua_cell AS (
    SELECT
        country,
        platform,
        network,
        ROUND(SUM(COALESCE(cost, 0))::numeric, 2) AS total_paid_spend,
        SUM(COALESCE(installs_mmp, 0)) AS total_paid_mmp_installs,
        ROUND((
            SUM(COALESCE(cost, 0)) / NULLIF(SUM(COALESCE(installs_mmp, 0)), 0)
        )::numeric, 4) AS overall_paid_cpi
    FROM a_game_ua_daily
    WHERE network NOT IN ('Organic', 'Unattributed', 'Store-Search')
    GROUP BY 1, 2, 3
),
true_paid_cells AS (
    SELECT
        country,
        platform,
        network,
        overall_paid_cpi
    FROM ua_cell
    WHERE COALESCE(total_paid_spend, 0) > 0
),
q1_roas AS (
    SELECT
        cp.network,
        cp.platform,
        cp.country,
        SUM(cp.proj_rev_d120_low) / NULLIF(SUM(cp.installs), 0) AS sep_ltv_d120_low,
        SUM(cp.proj_rev_d120_high) / NULLIF(SUM(cp.installs), 0) AS sep_ltv_d120_high,
        SUM(cp.proj_rev_d365_low) / NULLIF(SUM(cp.installs), 0) AS sep_ltv_1yr_low,
        SUM(cp.proj_rev_d365_high) / NULLIF(SUM(cp.installs), 0) AS sep_ltv_1yr_high
    FROM vw_game_a_cohort_projected cp
    WHERE install_date BETWEEN DATE '2025-09-01' AND DATE '2025-09-28'
    GROUP BY 1, 2, 3
)
	SELECT
	    u.network,
	    u.platform,
	    u.country,
	    ROUND(COALESCE(b.baseline_weekly_spend, 0)::numeric, 2) AS baseline_weekly_spend,
	    ROUND((COALESCE(b.baseline_weekly_spend, 0) * 12)::numeric, 2) AS baseline_12wk_spend,
	    ROUND(COALESCE(b.sep_cpi, 0)::numeric, 4) AS sep_baseline_cpi,
	    ROUND(COALESCE(b.sep_cpm, 0)::numeric, 4) AS sep_baseline_cpm,
	    ROUND((r.sep_ltv_d120_low / NULLIF(COALESCE(b.sep_cpi, 0), 0))::numeric, 4) AS sep_base_roas_d120_low,
	    ROUND((r.sep_ltv_d120_high / NULLIF(COALESCE(b.sep_cpi, 0), 0))::numeric, 4) AS sep_base_roas_d120_high,
	    ROUND((r.sep_ltv_1yr_low  / NULLIF(COALESCE(b.sep_cpi, 0), 0))::numeric, 4) AS sep_base_roas_1yr_low,
	    ROUND((r.sep_ltv_1yr_high  / NULLIF(COALESCE(b.sep_cpi, 0), 0))::numeric, 4) AS sep_base_roas_1yr_high,
	    CASE u.network
	        WHEN 'Net-A' THEN 0.35
	        WHEN 'Net-B' THEN 0.40
	        WHEN 'Net-C' THEN 0.45
	        WHEN 'Net-D' THEN 0.65
	    END AS k_val
	FROM true_paid_cells u
	LEFT JOIN baseline_sep b
	  ON u.network = b.network AND u.platform = b.platform AND u.country = b.country
	LEFT JOIN q1_roas r
	  ON u.network = r.network AND u.platform = r.platform AND u.country = r.country
	ORDER BY u.network, u.platform, baseline_weekly_spend desc




