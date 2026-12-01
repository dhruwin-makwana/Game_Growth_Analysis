-- ==========================================
-- 1A. GameA_cohorts (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'a_game_cohorts'
ORDER BY ordinal_position;

-- 2. Check row count, NULLs, blanks, whitespace, and date/numeric bounds
SELECT
    COUNT(*) AS total_rows,
    -- Date checks
    COUNT(*) FILTER (WHERE install_date IS NULL) AS null_dates,
    MIN(install_date) AS min_date,
    MAX(install_date) AS max_date,
    COUNT(*) FILTER (WHERE install_date > '2025-09-30') AS future_dates,
    -- Dimension NULLs & blanks
    COUNT(*) FILTER (WHERE platform IS NULL OR TRIM(platform) = '') AS blank_platform,
    COUNT(*) FILTER (WHERE country IS NULL OR TRIM(country) = '') AS blank_country,
    COUNT(*) FILTER (WHERE network IS NULL OR TRIM(network) = '') AS blank_network,
    COUNT(*) FILTER (WHERE campaign_id IS NULL OR TRIM(campaign_id) = '') AS blank_campaign,
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE country <> TRIM(country) OR country LIKE '%' || CHR(13) || '%') AS dirty_country,
    COUNT(*) FILTER (WHERE network <> TRIM(network) OR network LIKE '%' || CHR(13) || '%') AS dirty_network,
    COUNT(*) FILTER (WHERE campaign_id <> TRIM(campaign_id) OR campaign_id LIKE '%' || CHR(13) || '%') AS dirty_campaign,
-- Metric NULL check across ALL 38 numeric columns
    COUNT(*) FILTER (WHERE
        installs IS NULL OR
        retained_d1 IS NULL OR retained_d3 IS NULL OR retained_d7 IS NULL OR retained_d14 IS NULL OR
        retained_d30 IS NULL OR retained_d60 IS NULL OR retained_d90 IS NULL OR retained_d120 IS NULL OR
        ad_rev_d0 IS NULL OR ad_rev_d1 IS NULL OR ad_rev_d3 IS NULL OR ad_rev_d7 IS NULL OR ad_rev_d14 IS NULL OR
        ad_rev_d30 IS NULL OR ad_rev_d60 IS NULL OR ad_rev_d90 IS NULL OR ad_rev_d120 IS NULL OR ad_rev_d180 IS NULL OR
        iap_rev_d0 IS NULL OR iap_rev_d1 IS NULL OR iap_rev_d3 IS NULL OR iap_rev_d7 IS NULL OR iap_rev_d14 IS NULL OR
        iap_rev_d30 IS NULL OR iap_rev_d60 IS NULL OR iap_rev_d90 IS NULL OR iap_rev_d120 IS NULL OR iap_rev_d180 IS NULL OR
        ad_rev_all_sources_d0 IS NULL OR ad_rev_all_sources_d7 IS NULL OR ad_rev_all_sources_d30 IS NULL OR
        payers_d0 IS NULL OR payers_d1 IS NULL OR payers_d3 IS NULL OR payers_d7 IS NULL OR payers_d14 IS NULL OR payers_d30 IS NULL
    ) AS null_metrics,
    -- Negative value check across ALL 38 numeric columns
    COUNT(*) FILTER (WHERE
        installs < 0 OR
        retained_d1 < 0 OR retained_d3 < 0 OR retained_d7 < 0 OR retained_d14 < 0 OR
        retained_d30 < 0 OR retained_d60 < 0 OR retained_d90 < 0 OR retained_d120 < 0 OR
        ad_rev_d0 < 0 OR ad_rev_d1 < 0 OR ad_rev_d3 < 0 OR ad_rev_d7 < 0 OR ad_rev_d14 < 0 OR
        ad_rev_d30 < 0 OR ad_rev_d60 < 0 OR ad_rev_d90 < 0 OR ad_rev_d120 < 0 OR ad_rev_d180 < 0 OR
        iap_rev_d0 < 0 OR iap_rev_d1 < 0 OR iap_rev_d3 < 0 OR iap_rev_d7 < 0 OR iap_rev_d14 < 0 OR
        iap_rev_d30 < 0 OR iap_rev_d60 < 0 OR iap_rev_d90 < 0 OR iap_rev_d120 < 0 OR iap_rev_d180 < 0 OR
        ad_rev_all_sources_d0 < 0 OR ad_rev_all_sources_d7 < 0 OR ad_rev_all_sources_d30 < 0 OR
        payers_d0 < 0 OR payers_d1 < 0 OR payers_d3 < 0 OR payers_d7 < 0 OR payers_d14 < 0 OR payers_d30 < 0
    ) AS negative_values
FROM a_game_cohorts;

-- 3a. Inspect distinct categorical values (platform & network)
SELECT 'platform' AS col, platform AS val, COUNT(*) FROM a_game_cohorts GROUP BY 1, 2
UNION ALL
SELECT 'network' AS col, network AS val, COUNT(*) FROM a_game_cohorts GROUP BY 1, 2
ORDER BY col, val;

-- 3b. Check campaign_id casing consistency
SELECT COUNT(DISTINCT campaign_id) AS exact_distinct,
       COUNT(DISTINCT LOWER(campaign_id)) AS lower_distinct
FROM a_game_cohorts;

-- 3c. Validate country format (strictly 2 lowercase letters)
SELECT country, COUNT(*)
FROM a_game_cohorts
WHERE country !~ '^[a-z]{2}$'
GROUP BY country;

-- 4. Check for duplicate rows at the grain: (install_date, platform, country, network, campaign_id)
SELECT install_date, platform, country, network, campaign_id, COUNT(*) AS row_count
FROM a_game_cohorts
GROUP BY install_date, platform, country, network, campaign_id
HAVING COUNT(*) > 1;



-- ==========================================
-- 2A. GameB_cohorts (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'b_game_cohorts'
ORDER BY ordinal_position;

-- 2. Check row count, NULLs, blanks, whitespace, and date/numeric bounds
SELECT
    COUNT(*) AS total_rows,
    -- Date checks
    COUNT(*) FILTER (WHERE install_date IS NULL) AS null_dates,
    MIN(install_date) AS min_date,
    MAX(install_date) AS max_date,
    COUNT(*) FILTER (WHERE install_date > '2025-09-30') AS future_dates,
    -- Dimension NULLs & blanks
    COUNT(*) FILTER (WHERE platform IS NULL OR TRIM(platform) = '') AS blank_platform,
    COUNT(*) FILTER (WHERE country IS NULL OR TRIM(country) = '') AS blank_country,
    COUNT(*) FILTER (WHERE network IS NULL OR TRIM(network) = '') AS blank_network,
    COUNT(*) FILTER (WHERE campaign_id IS NULL OR TRIM(campaign_id) = '') AS blank_campaign,
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE country <> TRIM(country) OR country LIKE '%' || CHR(13) || '%') AS dirty_country,
    COUNT(*) FILTER (WHERE network <> TRIM(network) OR network LIKE '%' || CHR(13) || '%') AS dirty_network,
    COUNT(*) FILTER (WHERE campaign_id <> TRIM(campaign_id) OR campaign_id LIKE '%' || CHR(13) || '%') AS dirty_campaign,
-- Metric NULL check across ALL 38 numeric columns
    COUNT(*) FILTER (WHERE
        installs IS NULL OR
        retained_d1 IS NULL OR retained_d3 IS NULL OR retained_d7 IS NULL OR retained_d14 IS NULL OR
        retained_d30 IS NULL OR retained_d60 IS NULL OR retained_d90 IS NULL OR retained_d120 IS NULL OR
        ad_rev_d0 IS NULL OR ad_rev_d1 IS NULL OR ad_rev_d3 IS NULL OR ad_rev_d7 IS NULL OR ad_rev_d14 IS NULL OR
        ad_rev_d30 IS NULL OR ad_rev_d60 IS NULL OR ad_rev_d90 IS NULL OR ad_rev_d120 IS NULL OR ad_rev_d180 IS NULL OR
        iap_rev_d0 IS NULL OR iap_rev_d1 IS NULL OR iap_rev_d3 IS NULL OR iap_rev_d7 IS NULL OR iap_rev_d14 IS NULL OR
        iap_rev_d30 IS NULL OR iap_rev_d60 IS NULL OR iap_rev_d90 IS NULL OR iap_rev_d120 IS NULL OR iap_rev_d180 IS NULL OR
        ad_rev_all_sources_d0 IS NULL OR ad_rev_all_sources_d7 IS NULL OR ad_rev_all_sources_d30 IS NULL OR
        payers_d0 IS NULL OR payers_d1 IS NULL OR payers_d3 IS NULL OR payers_d7 IS NULL OR payers_d14 IS NULL OR payers_d30 IS NULL
    ) AS null_metrics,
    -- Negative value check across ALL 38 numeric columns
    COUNT(*) FILTER (WHERE
        installs < 0 OR
        retained_d1 < 0 OR retained_d3 < 0 OR retained_d7 < 0 OR retained_d14 < 0 OR
        retained_d30 < 0 OR retained_d60 < 0 OR retained_d90 < 0 OR retained_d120 < 0 OR
        ad_rev_d0 < 0 OR ad_rev_d1 < 0 OR ad_rev_d3 < 0 OR ad_rev_d7 < 0 OR ad_rev_d14 < 0 OR
        ad_rev_d30 < 0 OR ad_rev_d60 < 0 OR ad_rev_d90 < 0 OR ad_rev_d120 < 0 OR ad_rev_d180 < 0 OR
        iap_rev_d0 < 0 OR iap_rev_d1 < 0 OR iap_rev_d3 < 0 OR iap_rev_d7 < 0 OR iap_rev_d14 < 0 OR
        iap_rev_d30 < 0 OR iap_rev_d60 < 0 OR iap_rev_d90 < 0 OR iap_rev_d120 < 0 OR iap_rev_d180 < 0 OR
        ad_rev_all_sources_d0 < 0 OR ad_rev_all_sources_d7 < 0 OR ad_rev_all_sources_d30 < 0 OR
        payers_d0 < 0 OR payers_d1 < 0 OR payers_d3 < 0 OR payers_d7 < 0 OR payers_d14 < 0 OR payers_d30 < 0
    ) AS negative_values
FROM b_game_cohorts;

-- 3a. Inspect distinct categorical values (platform & network)
SELECT 'platform' AS col, platform AS val, COUNT(*) FROM b_game_cohorts GROUP BY 1, 2
UNION ALL
SELECT 'network' AS col, network AS val, COUNT(*) FROM b_game_cohorts GROUP BY 1, 2
ORDER BY col, val;

-- 3b. Check campaign_id casing consistency
SELECT COUNT(DISTINCT campaign_id) AS exact_distinct,
       COUNT(DISTINCT LOWER(campaign_id)) AS lower_distinct
FROM b_game_cohorts;

-- 3c. Validate country format (strictly 2 lowercase letters)
SELECT country, COUNT(*)
FROM b_game_cohorts
WHERE country !~ '^[a-z]{2}$'
GROUP BY country;

-- 4. Check for duplicate rows at the grain: (install_date, platform, country, network, campaign_id)
SELECT install_date, platform, country, network, campaign_id, COUNT(*) AS row_count
FROM b_game_cohorts
GROUP BY install_date, platform, country, network, campaign_id
HAVING COUNT(*) > 1;

