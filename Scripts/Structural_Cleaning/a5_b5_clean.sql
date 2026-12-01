-- ==========================================
-- 1A. a_game_creatives_daily (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'a_game_creatives_daily'
ORDER BY ordinal_position;

-- 2. Check row count, NULLs, blanks, whitespace, and date/numeric bounds
SELECT
    COUNT(*) AS total_rows,
    -- Date checks
    COUNT(*) FILTER (WHERE date IS NULL) AS null_dates,
    MIN(date) AS min_date,
    MAX(date) AS max_date,
    COUNT(*) FILTER (WHERE date > '2025-09-30') AS future_dates,
    -- Dimension NULLs & blanks
    COUNT(*) FILTER (WHERE platform IS NULL OR TRIM(platform) = '') AS blank_platform,
    COUNT(*) FILTER (WHERE country IS NULL OR TRIM(country) = '') AS blank_country,
    COUNT(*) FILTER (WHERE network IS NULL OR TRIM(network) = '') AS blank_network,
    COUNT(*) FILTER (WHERE campaign_id IS NULL OR TRIM(campaign_id) = '') AS blank_campaign,
    COUNT(*) FILTER (WHERE creative_id IS NULL OR TRIM(creative_id) = '') AS blank_creative,
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE country <> TRIM(country) OR country LIKE '%' || CHR(13) || '%') AS dirty_country,
    COUNT(*) FILTER (WHERE network <> TRIM(network) OR network LIKE '%' || CHR(13) || '%') AS dirty_network,
    COUNT(*) FILTER (WHERE campaign_id <> TRIM(campaign_id) OR campaign_id LIKE '%' || CHR(13) || '%') AS dirty_campaign,
    COUNT(*) FILTER (WHERE creative_id <> TRIM(creative_id) OR creative_id LIKE '%' || CHR(13) || '%') AS dirty_creative,
    -- Metric NULL check across ALL 14 numeric columns
    COUNT(*) FILTER (WHERE
        installs_mmp IS NULL OR
        installs_network_reported IS NULL OR
        cost IS NULL OR
        impressions_network_reported IS NULL OR
        clicks_network_reported IS NULL OR
        cohort_installs IS NULL OR
        retained_d1 IS NULL OR
        retained_d7 IS NULL OR
        ad_rev_d0 IS NULL OR
        iap_rev_d0 IS NULL OR
        ad_rev_d7 IS NULL OR
        iap_rev_d7 IS NULL OR
        ad_rev_d30 IS NULL OR
        iap_rev_d30 IS NULL
    ) AS null_metrics,
    -- Negative value check across ALL 14 numeric columns
    COUNT(*) FILTER (WHERE
        installs_mmp < 0 OR
        installs_network_reported < 0 OR
        cost < 0 OR
        impressions_network_reported < 0 OR
        clicks_network_reported < 0 OR
        cohort_installs < 0 OR
        retained_d1 < 0 OR
        retained_d7 < 0 OR
        ad_rev_d0 < 0 OR
        iap_rev_d0 < 0 OR
        ad_rev_d7 < 0 OR
        iap_rev_d7 < 0 OR
        ad_rev_d30 < 0 OR
        iap_rev_d30 < 0
    ) AS negative_values
FROM a_game_creatives_daily;

-- 3a. Inspect distinct categorical values (platform & network)
SELECT 'platform' AS col, platform AS val, COUNT(*) FROM a_game_creatives_daily GROUP BY 1, 2
UNION ALL
SELECT 'network' AS col, network AS val, COUNT(*) FROM a_game_creatives_daily GROUP BY 1, 2
ORDER BY col, val;

-- 3b. Check campaign_id and creative_id casing consistency
SELECT
    COUNT(DISTINCT campaign_id) AS exact_campaigns,
    COUNT(DISTINCT LOWER(campaign_id)) AS lower_campaigns,
    COUNT(DISTINCT creative_id) AS exact_creatives,
    COUNT(DISTINCT LOWER(creative_id)) AS lower_creatives
FROM a_game_creatives_daily;

-- 3c. Validate country format (strictly 2 lowercase letters)
SELECT country, COUNT(*)
FROM a_game_creatives_daily
WHERE country !~ '^[a-z]{2}$'
GROUP BY country;

-- 4. Check for duplicate rows at the grain: (date, platform, country, network, campaign_id, creative_id)
SELECT date, platform, country, network, campaign_id, creative_id, COUNT(*) AS row_count
FROM a_game_creatives_daily
GROUP BY date, platform, country, network, campaign_id, creative_id
HAVING COUNT(*) > 1;



-- ==========================================
-- 2A. b_game_creatives_daily (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'b_game_creatives_daily'
ORDER BY ordinal_position;

-- 2. Check row count, NULLs, blanks, whitespace, and date/numeric bounds
SELECT
    COUNT(*) AS total_rows,
    -- Date checks
    COUNT(*) FILTER (WHERE date IS NULL) AS null_dates,
    MIN(date) AS min_date,
    MAX(date) AS max_date,
    COUNT(*) FILTER (WHERE date > '2025-09-30') AS future_dates,
    -- Dimension NULLs & blanks
    COUNT(*) FILTER (WHERE platform IS NULL OR TRIM(platform) = '') AS blank_platform,
    COUNT(*) FILTER (WHERE country IS NULL OR TRIM(country) = '') AS blank_country,
    COUNT(*) FILTER (WHERE network IS NULL OR TRIM(network) = '') AS blank_network,
    COUNT(*) FILTER (WHERE campaign_id IS NULL OR TRIM(campaign_id) = '') AS blank_campaign,
    COUNT(*) FILTER (WHERE creative_id IS NULL OR TRIM(creative_id) = '') AS blank_creative,
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE country <> TRIM(country) OR country LIKE '%' || CHR(13) || '%') AS dirty_country,
    COUNT(*) FILTER (WHERE network <> TRIM(network) OR network LIKE '%' || CHR(13) || '%') AS dirty_network,
    COUNT(*) FILTER (WHERE campaign_id <> TRIM(campaign_id) OR campaign_id LIKE '%' || CHR(13) || '%') AS dirty_campaign,
    COUNT(*) FILTER (WHERE creative_id <> TRIM(creative_id) OR creative_id LIKE '%' || CHR(13) || '%') AS dirty_creative,
    -- Metric NULL check across ALL 14 numeric columns
    COUNT(*) FILTER (WHERE
        installs_mmp IS NULL OR
        installs_network_reported IS NULL OR
        cost IS NULL OR
        impressions_network_reported IS NULL OR
        clicks_network_reported IS NULL OR
        cohort_installs IS NULL OR
        retained_d1 IS NULL OR
        retained_d7 IS NULL OR
        ad_rev_d0 IS NULL OR
        iap_rev_d0 IS NULL OR
        ad_rev_d7 IS NULL OR
        iap_rev_d7 IS NULL OR
        ad_rev_d30 IS NULL OR
        iap_rev_d30 IS NULL
    ) AS null_metrics,
    -- Negative value check across ALL 14 numeric columns
    COUNT(*) FILTER (WHERE
        installs_mmp < 0 OR
        installs_network_reported < 0 OR
        cost < 0 OR
        impressions_network_reported < 0 OR
        clicks_network_reported < 0 OR
        cohort_installs < 0 OR
        retained_d1 < 0 OR
        retained_d7 < 0 OR
        ad_rev_d0 < 0 OR
        iap_rev_d0 < 0 OR
        ad_rev_d7 < 0 OR
        iap_rev_d7 < 0 OR
        ad_rev_d30 < 0 OR
        iap_rev_d30 < 0
    ) AS negative_values
FROM b_game_creatives_daily;

-- 3a. Inspect distinct categorical values (platform & network)
SELECT 'platform' AS col, platform AS val, COUNT(*) FROM b_game_creatives_daily GROUP BY 1, 2
UNION ALL
SELECT 'network' AS col, network AS val, COUNT(*) FROM b_game_creatives_daily GROUP BY 1, 2
ORDER BY col, val;

-- 3b. Check campaign_id and creative_id casing consistency
SELECT
    COUNT(DISTINCT campaign_id) AS exact_campaigns,
    COUNT(DISTINCT LOWER(campaign_id)) AS lower_campaigns,
    COUNT(DISTINCT creative_id) AS exact_creatives,
    COUNT(DISTINCT LOWER(creative_id)) AS lower_creatives
FROM b_game_creatives_daily;

-- 3c. Validate country format (strictly 2 lowercase letters)
SELECT country, COUNT(*)
FROM b_game_creatives_daily
WHERE country !~ '^[a-z]{2}$'
GROUP BY country;

-- 4. Check for duplicate rows at the grain: (date, platform, country, network, campaign_id, creative_id)
SELECT date, platform, country, network, campaign_id, creative_id, COUNT(*) AS row_count
FROM b_game_creatives_daily
GROUP BY date, platform, country, network, campaign_id, creative_id
HAVING COUNT(*) > 1;