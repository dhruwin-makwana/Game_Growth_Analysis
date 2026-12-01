-- ==========================================
-- 1A. a_game_telemetry_retention (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'a_game_telemetry_retention'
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
    COUNT(*) FILTER (WHERE install_type IS NULL OR TRIM(install_type) = '') AS blank_install_type,
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE install_type <> TRIM(install_type) OR install_type LIKE '%' || CHR(13) || '%') AS dirty_install_type,
    -- Metric NULL check across ALL 6 numeric columns
    COUNT(*) FILTER (WHERE
        cohort_users IS NULL OR
        active_day1 IS NULL OR
        active_day3 IS NULL OR
        active_day7 IS NULL OR
        active_day14 IS NULL OR
        active_day30 IS NULL
    ) AS null_metrics,
    -- Negative value check across ALL 6 numeric columns
    COUNT(*) FILTER (WHERE
        cohort_users < 0 OR
        active_day1 < 0 OR
        active_day3 < 0 OR
        active_day7 < 0 OR
        active_day14 < 0 OR
        active_day30 < 0
    ) AS negative_values
FROM a_game_telemetry_retention;

-- 3. Inspect distinct categorical values (platform & install_type)
SELECT 'platform' AS col, platform AS val, COUNT(*) FROM a_game_telemetry_retention GROUP BY 1, 2
UNION ALL
SELECT 'install_type' AS col, install_type AS val, COUNT(*) FROM a_game_telemetry_retention GROUP BY 1, 2
ORDER BY col, val;

-- 4. Check for duplicate rows at the grain: (install_date, platform, install_type)
SELECT install_date, platform, install_type, COUNT(*) AS row_count
FROM a_game_telemetry_retention
GROUP BY install_date, platform, install_type
HAVING COUNT(*) > 1;


-- ==========================================
-- 2A. b_game_telemetry_retention (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, numeric_precision, numeric_scale
FROM information_schema.columns
WHERE table_name = 'b_game_telemetry_retention'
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
    COUNT(*) FILTER (WHERE install_type IS NULL OR TRIM(install_type) = '') AS blank_install_type,
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE platform <> TRIM(platform) OR platform LIKE '%' || CHR(13) || '%') AS dirty_platform,
    COUNT(*) FILTER (WHERE install_type <> TRIM(install_type) OR install_type LIKE '%' || CHR(13) || '%') AS dirty_install_type,
    -- Metric NULL check across ALL 6 numeric columns
    COUNT(*) FILTER (WHERE
        cohort_users IS NULL OR
        active_day1 IS NULL OR
        active_day3 IS NULL OR
        active_day7 IS NULL OR
        active_day14 IS NULL OR
        active_day30 IS NULL
    ) AS null_metrics,
    -- Negative value check across ALL 6 numeric columns
    COUNT(*) FILTER (WHERE
        cohort_users < 0 OR
        active_day1 < 0 OR
        active_day3 < 0 OR
        active_day7 < 0 OR
        active_day14 < 0 OR
        active_day30 < 0
    ) AS negative_values
FROM b_game_telemetry_retention;

-- 3. Inspect distinct categorical values (platform & install_type)
SELECT 'platform' AS col, platform AS val, COUNT(*) FROM b_game_telemetry_retention GROUP BY 1, 2
UNION ALL
SELECT 'install_type' AS col, install_type AS val, COUNT(*) FROM b_game_telemetry_retention GROUP BY 1, 2
ORDER BY col, val;

-- 4. Check for duplicate rows at the grain: (install_date, platform, install_type)
SELECT install_date, platform, install_type, COUNT(*) AS row_count
FROM b_game_telemetry_retention
GROUP BY install_date, platform, install_type
HAVING COUNT(*) > 1;