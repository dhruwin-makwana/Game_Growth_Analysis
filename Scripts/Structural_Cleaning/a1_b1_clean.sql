-- ==========================================
-- 1A. a_game_ua_daily (inspection)
-- ==========================================

-- 1. Re-check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'a_game_ua_daily'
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
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE country <> TRIM(country) OR country LIKE '%' || CHR(13) || '%') AS dirty_country,
    COUNT(*) FILTER (WHERE network <> TRIM(network) OR network LIKE '%' || CHR(13) || '%') AS dirty_network,
    COUNT(*) FILTER (WHERE campaign_id <> TRIM(campaign_id) OR campaign_id LIKE '%' || CHR(13) || '%') AS dirty_campaign,
    -- Metric NULL checks
    COUNT(*) FILTER (WHERE installs_mmp IS NULL) AS null_installs_mmp,
    COUNT(*) FILTER (WHERE installs_network_reported IS NULL) AS null_installs_net,
    COUNT(*) FILTER (WHERE cost IS NULL) AS null_cost,
    COUNT(*) FILTER (WHERE clicks_network_reported IS NULL) AS null_clicks,
    COUNT(*) FILTER (WHERE impressions_network_reported IS NULL) AS null_impressions,
    -- Negative value checks
    COUNT(*) FILTER (WHERE installs_mmp < 0 OR installs_network_reported < 0 OR cost < 0 OR clicks_network_reported < 0 OR impressions_network_reported < 0) AS negative_values
FROM a_game_ua_daily;

-- 3a. Inspect distinct categorical values (check casing, typos, unexpected categories)
SELECT 'platform' AS col, platform AS val, COUNT(*) FROM a_game_ua_daily GROUP BY 1, 2
UNION ALL
SELECT 'network' AS col, network AS val, COUNT(*) FROM a_game_ua_daily GROUP BY 1, 2
ORDER BY col, val;

-- 3b. Check campaign_id casing consistency
SELECT COUNT(DISTINCT campaign_id) AS exact_distinct,
       COUNT(DISTINCT LOWER(campaign_id)) AS lower_distinct
FROM a_game_ua_daily;

-- 3c. Validate country format (strictly 2 lowercase letters)
SELECT country, LENGTH(country) AS len, COUNT(*)
FROM a_game_ua_daily
WHERE LENGTH(country) <> 2
   OR country !~ '^[a-z]{2}$'
GROUP BY country, LENGTH(country);

-- 4. Check for duplicate rows at the documented grain: (date, platform, country, network, campaign_id)
SELECT date, platform, country, network, campaign_id, COUNT(*) AS row_count
FROM a_game_ua_daily
GROUP BY date, platform, country, network, campaign_id
HAVING COUNT(*) > 1;


-- ==========================================
-- 2A. b_game_ua_daily (inspection)
-- ==========================================

-- 1. Re-check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'b_game_ua_daily'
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
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE country <> TRIM(country) OR country LIKE '%' || CHR(13) || '%') AS dirty_country,
    COUNT(*) FILTER (WHERE network <> TRIM(network) OR network LIKE '%' || CHR(13) || '%') AS dirty_network,
    COUNT(*) FILTER (WHERE campaign_id <> TRIM(campaign_id) OR campaign_id LIKE '%' || CHR(13) || '%') AS dirty_campaign,
    -- Metric NULL checks
    COUNT(*) FILTER (WHERE installs_mmp IS NULL) AS null_installs_mmp,
    COUNT(*) FILTER (WHERE installs_network_reported IS NULL) AS null_installs_net,
    COUNT(*) FILTER (WHERE cost IS NULL) AS null_cost,
    COUNT(*) FILTER (WHERE clicks_network_reported IS NULL) AS null_clicks,
    COUNT(*) FILTER (WHERE impressions_network_reported IS NULL) AS null_impressions,
    -- Negative value checks
    COUNT(*) FILTER (WHERE installs_mmp < 0 OR installs_network_reported < 0 OR cost < 0 OR clicks_network_reported < 0 OR impressions_network_reported < 0) AS negative_values
FROM b_game_ua_daily;

-- 3a. Inspect distinct categorical values (check casing, typos, unexpected categories)
SELECT 'platform' AS col, platform AS val, COUNT(*) FROM b_game_ua_daily GROUP BY 1, 2
UNION ALL
SELECT 'network' AS col, network AS val, COUNT(*) FROM b_game_ua_daily GROUP BY 1, 2
ORDER BY col, val;

-- 3b. Inspect distinct categorical values (check casing)
SELECT COUNT(DISTINCT campaign_id) AS exact_distinct,
       COUNT(DISTINCT LOWER(campaign_id)) AS lower_distinct
FROM b_game_ua_daily

-- 3b. Inspect distinct categorical values (check casing)
SELECT country, LENGTH(country) AS len, COUNT(*)
FROM b_game_ua_daily
WHERE LENGTH(country) <> 2
   OR country !~ '^[a-z]{2}$'
GROUP BY country, LENGTH(country);

-- 4. Check for duplicate rows at the documented grain: (date, platform, country, network, campaign_id)
SELECT date, platform, country, network, campaign_id, COUNT(*) AS row_count
FROM b_game_ua_daily
GROUP BY date, platform, country, network, campaign_id
HAVING COUNT(*) > 1;




