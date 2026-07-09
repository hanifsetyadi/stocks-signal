 -- =============================================================
-- gold_weekly_performance.sql
-- Layer   : Gold
-- Source  : silver.silver_stock_prices
-- Purpose : Agregasi performa mingguan per ticker
-- Grain   : 1 row per ticker per minggu
-- Dashboard use: grafik return mingguan, tren volume mingguan
-- =============================================================

WITH weekly AS (
    SELECT
        ticker,
        sector,
        industry,

        DATE_TRUNC('week', date)::DATE          AS week_start,

        FIRST_VALUE(open) OVER (
            PARTITION BY ticker, DATE_TRUNC('week', date)
            ORDER BY date
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        )                                       AS open_week,

        LAST_VALUE(close) OVER (
            PARTITION BY ticker, DATE_TRUNC('week', date)
            ORDER BY date
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        )                                       AS close_week,

        MAX(high) OVER (
            PARTITION BY ticker, DATE_TRUNC('week', date)
        )                                       AS high_week,

        MIN(low) OVER (
            PARTITION BY ticker, DATE_TRUNC('week', date)
        )                                       AS low_week,

        SUM(volume) OVER (
            PARTITION BY ticker, DATE_TRUNC('week', date)
        )                                       AS total_volume_week,

        AVG(volume) OVER (
            PARTITION BY ticker, DATE_TRUNC('week', date)
        )                                       AS avg_volume_week,

        MAX(volatility_7d) OVER (
            PARTITION BY ticker, DATE_TRUNC('week', date)
        )                                       AS max_volatility_week,

        SUM(is_volume_spike::INT) OVER (
            PARTITION BY ticker, DATE_TRUNC('week', date)
        )                                       AS volume_spike_days,

        COUNT(*) OVER (
            PARTITION BY ticker, DATE_TRUNC('week', date)
        )                                       AS trading_days_count

    FROM {{ ref('silver_stock_prices') }}
),

deduped AS (
    SELECT DISTINCT
        ticker,
        sector,
        industry,
        week_start,
        open_week,
        close_week,
        high_week,
        low_week,
        total_volume_week,
        avg_volume_week,
        max_volatility_week,
        volume_spike_days,
        trading_days_count
    FROM weekly
)

SELECT
    ticker,
    sector,
    industry,
    week_start,
    open_week,
    close_week,
    high_week,
    low_week,
    total_volume_week,
    ROUND(avg_volume_week, 0)::BIGINT           AS avg_volume_week,
    ROUND(max_volatility_week, 4)               AS max_volatility_week,
    volume_spike_days,
    trading_days_count,

    -- Return mingguan: ini kolom utama untuk chart di dashboard
    ROUND(
        (close_week - open_week) / NULLIF(open_week, 0) * 100,
    4)                                          AS weekly_return_pct,

    -- Label mudah dibaca untuk dashboard filter
    CASE
        WHEN (close_week - open_week) / NULLIF(open_week, 0) * 100 > 0 THEN 'positive'
        WHEN (close_week - open_week) / NULLIF(open_week, 0) * 100 < 0 THEN 'negative'
        ELSE 'flat'
    END                                         AS weekly_return_direction

FROM deduped
ORDER BY ticker, week_start
