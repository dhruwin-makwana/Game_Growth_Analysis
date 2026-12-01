-- ==========================================
-- 1A. a_game_telemetry_daily (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'a_game_telemetry_daily'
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
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE country <> TRIM(country) OR country LIKE '%' || CHR(13) || '%') AS dirty_country,
    -- Metric NULL check across ALL 12 numeric columns
    COUNT(*) FILTER (WHERE
        dau IS NULL OR
        new_installs IS NULL OR
        new_reinstalls IS NULL OR
        banner_imps IS NULL OR
        interstitial_imps IS NULL OR
        rewarded_imps IS NULL OR
        banner_rev IS NULL OR
        interstitial_rev IS NULL OR
        rewarded_rev IS NULL OR
        iap_rev IS NULL OR
        payers IS NULL OR
        session_minutes IS NULL
    ) AS null_metrics,
    -- Negative value check across ALL 12 numeric columns
    COUNT(*) FILTER (WHERE
        dau < 0 OR
        new_installs < 0 OR
        new_reinstalls < 0 OR
        banner_imps < 0 OR
        interstitial_imps < 0 OR
        rewarded_imps < 0 OR
        banner_rev < 0 OR
        interstitial_rev < 0 OR
        rewarded_rev < 0 OR
        iap_rev < 0 OR
        payers < 0 OR
        session_minutes < 0
    ) AS negative_values
FROM a_game_telemetry_daily;

-- 3a. Inspect distinct categorical values (platform)
SELECT platform AS val, COUNT(*)
FROM a_game_telemetry_daily
GROUP BY platform
ORDER BY platform;

-- 3b. Validate country format (strictly 2 lowercase letters)
SELECT country, COUNT(*)
FROM a_game_telemetry_daily
WHERE country !~ '^[a-z]{2}$'
GROUP BY country;

-- 4. Check for duplicate rows at the grain: (date, platform, country)
SELECT date, platform, country, COUNT(*) AS row_count
FROM a_game_telemetry_daily
GROUP BY date, platform, country
HAVING COUNT(*) > 1;


-- ==========================================
-- 1B-FIX. a_game_telemetry_daily (NULL Country Investigation & Cleanup)
-- ==========================================

-- 1. Check if 'na' (Namibia) exists to rule out a CSV 'NA' -> NULL import parsing bug
SELECT COUNT(*) AS namibia_rows
FROM a_game_telemetry_daily
WHERE country = 'na';

-- 2. Quantify impact of the 217 NULL country rows (verify whether they hold real DAU/revenue)
SELECT
    platform,
    COUNT(*) AS row_count,
    MIN(date) AS min_date,
    MAX(date) AS max_date,
    SUM(dau) AS total_dau,
    SUM(new_installs) AS total_installs,
    SUM(banner_rev + interstitial_rev + rewarded_rev + iap_rev) AS total_rev
FROM a_game_telemetry_daily
WHERE country IS NULL
GROUP BY platform;

-- 3. Verify no existing 'xx' or 'unknown' rows collide on the (date, platform, country) grain
SELECT date, platform, COUNT(*)
FROM a_game_telemetry_daily
WHERE country IS NULL OR country IN ('unknown', 'xx')
GROUP BY date, platform
HAVING COUNT(*) > 1;

-- 4. Standardize NULL country codes to 'xx' (ISO 3166-1 alpha-2 unknown/unspecified code)
--    Rationale: Rows represent genuine unresolved Geo-IP traffic (3,524 DAU; ~$1,627.69 rev).
UPDATE a_game_telemetry_daily
SET country = 'xx'
WHERE country IS NULL;




-- ==========================================
-- 2A. b_game_telemetry_daily (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'b_game_telemetry_daily'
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
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE country <> TRIM(country) OR country LIKE '%' || CHR(13) || '%') AS dirty_country,
    -- Metric NULL check across ALL 12 numeric columns
    COUNT(*) FILTER (WHERE
        dau IS NULL OR
        new_installs IS NULL OR
        new_reinstalls IS NULL OR
        banner_imps IS NULL OR
        interstitial_imps IS NULL OR
        rewarded_imps IS NULL OR
        banner_rev IS NULL OR
        interstitial_rev IS NULL OR
        rewarded_rev IS NULL OR
        iap_rev IS NULL OR
        payers IS NULL OR
        session_minutes IS NULL
    ) AS null_metrics,
    -- Negative value check across ALL 12 numeric columns
    COUNT(*) FILTER (WHERE
        dau < 0 OR
        new_installs < 0 OR
        new_reinstalls < 0 OR
        banner_imps < 0 OR
        interstitial_imps < 0 OR
        rewarded_imps < 0 OR
        banner_rev < 0 OR
        interstitial_rev < 0 OR
        rewarded_rev < 0 OR
        iap_rev < 0 OR
        payers < 0 OR
        session_minutes < 0
    ) AS negative_values
FROM b_game_telemetry_daily;

-- 3a. Inspect distinct categorical values (platform)
SELECT platform AS val, COUNT(*)
FROM b_game_telemetry_daily
GROUP BY platform
ORDER BY platform;

-- 3b. Validate country format (strictly 2 lowercase letters)
SELECT country, COUNT(*)
FROM b_game_telemetry_daily
WHERE country !~ '^[a-z]{2}$'
GROUP BY country;

-- 4. Check for duplicate rows at the grain: (date, platform, country)
SELECT date, platform, country, COUNT(*) AS row_count
FROM b_game_telemetry_daily
GROUP BY date, platform, country
HAVING COUNT(*) > 1;


-- ==========================================
-- 2B-FIX. b_game_telemetry_daily (NULL Country Investigation & Cleanup)
-- ==========================================

-- 1. Check if 'na' (Namibia) exists to rule out a CSV 'NA' -> NULL import parsing bug
SELECT COUNT(*) AS namibia_rows
FROM b_game_telemetry_daily
WHERE country = 'na';

-- 2. Quantify impact of the 217 NULL country rows (verify whether they hold real DAU/revenue)
SELECT
    platform,
    COUNT(*) AS row_count,
    MIN(date) AS min_date,
    MAX(date) AS max_date,
    SUM(dau) AS total_dau,
    SUM(new_installs) AS total_installs,
    SUM(banner_rev + interstitial_rev + rewarded_rev + iap_rev) AS total_rev
FROM b_game_telemetry_daily
WHERE country IS NULL
GROUP BY platform;

-- 3. Verify no existing 'xx' or 'unknown' rows collide on the (date, platform, country) grain
SELECT date, platform, COUNT(*)
FROM b_game_telemetry_daily
WHERE country IS NULL OR country IN ('unknown', 'xx')
GROUP BY date, platform
HAVING COUNT(*) > 1;

-- 4. Standardize NULL country codes to 'xx' (ISO 3166-1 alpha-2 unknown/unspecified code)
--    Rationale: Rows represent genuine unresolved Geo-IP traffic (2,150 DAU; ~$9.19 rev).
UPDATE b_game_telemetry_daily
SET country = 'xx'
WHERE country IS NULL;
