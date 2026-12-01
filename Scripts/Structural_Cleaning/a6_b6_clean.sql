-- ==========================================
-- 1A. a_game_creatives_catalog (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, character_maximum_length
FROM information_schema.columns
WHERE table_name = 'a_game_creatives_catalog'
ORDER BY ordinal_position;

-- 2. Check row count, NULLs, blanks, whitespace, and date bounds/logic
SELECT
    COUNT(*) AS total_rows,
    -- Date checks
    COUNT(*) FILTER (WHERE first_seen IS NULL) AS null_first_seen,
    COUNT(*) FILTER (WHERE last_seen IS NULL) AS null_last_seen,
    MIN(first_seen) AS min_first_seen,
    MAX(first_seen) AS max_first_seen,
    MIN(last_seen) AS min_last_seen,
    MAX(last_seen) AS max_last_seen,
    COUNT(*) FILTER (WHERE first_seen > '2025-09-30' OR last_seen > '2025-09-30') AS future_dates,
    COUNT(*) FILTER (WHERE first_seen > last_seen) AS inverted_date_ranges,
    -- Dimension NULLs & blanks
    COUNT(*) FILTER (WHERE creative_id IS NULL OR TRIM(creative_id) = '') AS blank_creative,
    COUNT(*) FILTER (WHERE network IS NULL OR TRIM(network) = '') AS blank_network,
    COUNT(*) FILTER (WHERE creative_type IS NULL OR TRIM(creative_type) = '') AS blank_creative_type,
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE creative_id <> TRIM(creative_id) OR creative_id LIKE '%' || CHR(13) || '%') AS dirty_creative,
    COUNT(*) FILTER (WHERE network <> TRIM(network) OR network LIKE '%' || CHR(13) || '%') AS dirty_network,
    COUNT(*) FILTER (WHERE creative_type <> TRIM(creative_type) OR creative_type LIKE '%' || CHR(13) || '%') AS dirty_creative_type
FROM a_game_creatives_catalog;

-- 3a. Inspect distinct categorical values (network & creative_type)
SELECT 'network' AS col, network AS val, COUNT(*) FROM a_game_creatives_catalog GROUP BY 1, 2
UNION ALL
SELECT 'creative_type' AS col, creative_type AS val, COUNT(*) FROM a_game_creatives_catalog GROUP BY 1, 2
ORDER BY col, val;

-- 3b. Check creative_id casing consistency
SELECT
    COUNT(DISTINCT creative_id) AS exact_creatives,
    COUNT(DISTINCT LOWER(creative_id)) AS lower_creatives
FROM a_game_creatives_catalog;

-- 4a. Check for duplicate rows at the grain: (creative_id, network)
SELECT creative_id, network, COUNT(*) AS row_count
FROM a_game_creatives_catalog
GROUP BY creative_id, network
HAVING COUNT(*) > 1;

-- 4b. Check if creative_id alone is unique or shared across multiple networks
SELECT creative_id, COUNT(*) AS row_count
FROM a_game_creatives_catalog
GROUP BY creative_id
HAVING COUNT(*) > 1;



-- ==========================================
-- 2A. b_game_creatives_catalog (inspection)
-- ==========================================

-- 1. Check column data types
SELECT column_name, data_type, character_maximum_length
FROM information_schema.columns
WHERE table_name = 'b_game_creatives_catalog'
ORDER BY ordinal_position;

-- 2. Check row count, NULLs, blanks, whitespace, and date bounds/logic
SELECT
    COUNT(*) AS total_rows,
    -- Date checks
    COUNT(*) FILTER (WHERE first_seen IS NULL) AS null_first_seen,
    COUNT(*) FILTER (WHERE last_seen IS NULL) AS null_last_seen,
    MIN(first_seen) AS min_first_seen,
    MAX(first_seen) AS max_first_seen,
    MIN(last_seen) AS min_last_seen,
    MAX(last_seen) AS max_last_seen,
    COUNT(*) FILTER (WHERE first_seen > '2025-09-30' OR last_seen > '2025-09-30') AS future_dates,
    COUNT(*) FILTER (WHERE first_seen > last_seen) AS inverted_date_ranges,
    -- Dimension NULLs & blanks
    COUNT(*) FILTER (WHERE creative_id IS NULL OR TRIM(creative_id) = '') AS blank_creative,
    COUNT(*) FILTER (WHERE network IS NULL OR TRIM(network) = '') AS blank_network,
    COUNT(*) FILTER (WHERE creative_type IS NULL OR TRIM(creative_type) = '') AS blank_creative_type,
    -- Whitespace / hidden carriage return (\r) checks
    COUNT(*) FILTER (WHERE creative_id <> TRIM(creative_id) OR creative_id LIKE '%' || CHR(13) || '%') AS dirty_creative,
    COUNT(*) FILTER (WHERE network <> TRIM(network) OR network LIKE '%' || CHR(13) || '%') AS dirty_network,
    COUNT(*) FILTER (WHERE creative_type <> TRIM(creative_type) OR creative_type LIKE '%' || CHR(13) || '%') AS dirty_creative_type
FROM b_game_creatives_catalog;

-- 3a. Inspect distinct categorical values (network & creative_type)
SELECT 'network' AS col, network AS val, COUNT(*) FROM b_game_creatives_catalog GROUP BY 1, 2
UNION ALL
SELECT 'creative_type' AS col, creative_type AS val, COUNT(*) FROM b_game_creatives_catalog GROUP BY 1, 2
ORDER BY col, val;

-- 3b. Check creative_id casing consistency
SELECT
    COUNT(DISTINCT creative_id) AS exact_creatives,
    COUNT(DISTINCT LOWER(creative_id)) AS lower_creatives
FROM b_game_creatives_catalog;

-- 4a. Check for duplicate rows at the grain: (creative_id, network)
SELECT creative_id, network, COUNT(*) AS row_count
FROM b_game_creatives_catalog
GROUP BY creative_id, network
HAVING COUNT(*) > 1;

-- 4b. Check if creative_id alone is unique or shared across multiple networks
SELECT creative_id, COUNT(*) AS row_count
FROM b_game_creatives_catalog
GROUP BY creative_id
HAVING COUNT(*) > 1;