-- =============================================================
-- gold_monthly_sector_performance.sql
-- Layer   : Gold
-- Source  : silver.silver_stock_prices
-- Purpose : Performa bulanan per sektor
-- Grain   : 1 row per sector per bulan
-- Dashboard use: perbandingan antar sektor, sektor terbaik/terburuk
-- =============================================================

WITH monthly_per_ticker AS (
    SELECT
        ticker,
        sector,
        DATE_TRUNC('month', date)::DATE         AS month_start,

        ROUND(
            (LAST_VALUE(close) OVER w_month - FIRST_VALUE(close) OVER w_month)
            / NULLIF(FIRST_VALUE(close) OVER w_month, 0) * 100,
        4)                                      AS monthly_return_pct,

        AVG(volume) OVER (
            PARTITION BY ticker, DATE_TRUNC('month', date)
        )                                       AS avg_volume_month,

        AVG(volatility_30d) OVER (
            PARTITION BY ticker, DATE_TRUNC('month', date)
        )                                       AS avg_volatility_month,

        SUM(is_volume_spike::INT) OVER (
            PARTITION BY ticker, DATE_TRUNC('month', date)
        )                                       AS volume_spike_days

    FROM {{ ref('silver_stock_prices') }}
    WINDOW w_month AS (
        PARTITION BY ticker, DATE_TRUNC('month', date)
        ORDER BY date
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    )
),

monthly_ticker_ranked AS (
    SELECT DISTINCT
        ticker,
        sector,
        month_start,
        monthly_return_pct,
        avg_volume_month,
        avg_volatility_month,
        volume_spike_days,
        
        ROW_NUMBER() OVER(PARTITION BY sector, month_start ORDER BY monthly_return_pct DESC) AS rank_best,
        ROW_NUMBER() OVER(PARTITION BY sector, month_start ORDER BY monthly_return_pct ASC)  AS rank_worst
    FROM monthly_per_ticker
),

sector_aggregated AS (
    SELECT
        sector,
        month_start,

        ROUND(AVG(monthly_return_pct), 4)       AS avg_return_pct,
        ROUND(MAX(monthly_return_pct), 4)       AS max_return_pct,
        ROUND(MIN(monthly_return_pct), 4)       AS min_return_pct,

        MAX(CASE WHEN rank_best = 1 THEN ticker END)   AS best_ticker,
        MAX(CASE WHEN rank_worst = 1 THEN ticker END)  AS worst_ticker,

        ROUND(SUM(avg_volume_month), 0)::BIGINT AS total_avg_volume,

        ROUND(AVG(avg_volatility_month), 4)     AS avg_volatility,

        COUNT(DISTINCT ticker)                  AS ticker_count,

        ROUND(
            SUM(CASE WHEN monthly_return_pct > 0 THEN 1 ELSE 0 END)::NUMERIC
            / NULLIF(COUNT(*), 0) * 100,
        1)                                      AS pct_tickers_positive

    FROM monthly_ticker_ranked
    GROUP BY sector, month_start
)

SELECT
    sector,
    month_start,

    EXTRACT(YEAR FROM month_start)::INT         AS year,
    EXTRACT(MONTH FROM month_start)::INT        AS month,

    avg_return_pct,
    max_return_pct,
    min_return_pct,
    best_ticker,
    worst_ticker,
    total_avg_volume,
    avg_volatility,
    ticker_count,
    pct_tickers_positive,

    RANK() OVER (
        PARTITION BY month_start
        ORDER BY avg_return_pct DESC
    )                                           AS sector_rank_by_return

FROM sector_aggregated
ORDER BY month_start, sector_rank_by_return