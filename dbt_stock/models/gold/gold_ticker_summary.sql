-- =============================================================
-- gold_ticker_summary.sql
-- Layer   : Gold
-- Source  : silver.silver_stock_prices
-- Purpose : Snapshot ringkasan keseluruhan per emiten
-- Grain   : 1 row per ticker
-- Dashboard use: tabel overview semua emiten, scorecard widget
-- =============================================================

WITH latest_ordered AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY ticker
               ORDER BY date DESC
           ) AS row_num
    FROM {{ ref('silver_stock_prices') }}
),

latest AS (
    SELECT * FROM latest_ordered
    WHERE row_num = 1
),

ytd_ordered AS (
    SELECT
        ticker,
        FIRST_VALUE(close) OVER (
            PARTITION BY ticker
            ORDER BY date ASC
        ) AS close_ytd_start,
        ROW_NUMBER() OVER (
            PARTITION BY ticker 
            ORDER BY date ASC
        ) AS row_num
    FROM {{ ref('silver_stock_prices') }}
    WHERE EXTRACT(YEAR FROM date) = EXTRACT(YEAR FROM CURRENT_DATE)
),

ytd AS (
    SELECT ticker, close_ytd_start
    FROM ytd_ordered
    WHERE row_num = 1
),

one_year_ordered AS (
    SELECT
        ticker,
        FIRST_VALUE(close) OVER (
            PARTITION BY ticker
            ORDER BY date ASC
        ) AS close_1y_start,
        ROW_NUMBER() OVER (
            PARTITION BY ticker 
            ORDER BY date ASC
        ) AS row_num
    FROM {{ ref('silver_stock_prices') }}
    WHERE date >= CURRENT_DATE - INTERVAL '365 days'
),

one_year AS (
    SELECT ticker, close_1y_start
    FROM one_year_ordered
    WHERE row_num = 1
),

stats AS (
    SELECT
        ticker,
        COUNT(*)                                                AS total_trading_days,
        ROUND(AVG(daily_return_pct), 4)                         AS avg_daily_return_pct,
        ROUND(AVG(volume), 0)::BIGINT                           AS avg_daily_volume,
        ROUND(AVG(volatility_30d), 4)                           AS avg_volatility,
        ROUND(MAX(volatility_30d), 4)                           AS max_volatility_ever,
        SUM(is_volume_spike::INT)                               AS total_volume_spike_days,
        SUM(CASE WHEN daily_return_pct > 0 THEN 1 ELSE 0 END)   AS positive_days,
        SUM(CASE WHEN daily_return_pct < 0 THEN 1 ELSE 0 END)   AS negative_days,
        MIN(date)                                               AS data_start_date,
        MAX(date)                                               AS data_end_date
    FROM {{ ref('silver_stock_prices') }}
    WHERE daily_return_pct IS NOT NULL
    GROUP BY ticker
)

SELECT
    -- Identifiers
    l.ticker,
    l.sector,
    l.industry,

    -- Recent price & moving averages
    l.close                                                     AS latest_close,
    l.date                                                      AS latest_date,
    l.ma_7,
    l.ma_30,
    l.ma_90,
    l.price_vs_ma30_signal,
    l.week_52_high,
    l.week_52_low,
    l.pct_from_52w_high,
    l.pct_from_52w_low,

    -- Returns
    ROUND(
        (l.close - o.close_1y_start) / NULLIF(o.close_1y_start, 0) * 100,
    2)                                                          AS return_1y_pct,

    ROUND(
        (l.close - y.close_ytd_start) / NULLIF(y.close_ytd_start, 0) * 100,
    2)                                                          AS return_ytd_pct,

    l.cumulative_return_pct                                     AS return_all_time_pct,

    -- Volume & Volatility
    s.avg_daily_volume,
    l.volume                                                    AS latest_volume,
    l.volume_vs_30d_avg                                         AS latest_volume_vs_avg,
    s.avg_volatility,
    s.max_volatility_ever,
    l.volatility_30d                                            AS latest_volatility_30d,

    -- Historical stats
    s.total_trading_days,
    s.total_volume_spike_days,
    s.positive_days,
    s.negative_days,
    ROUND(
        s.positive_days::NUMERIC / NULLIF(s.total_trading_days, 0) * 100,
    1)                                                          AS win_rate_pct,

    s.data_start_date,
    s.data_end_date

FROM latest l
LEFT JOIN stats s
    ON l.ticker = s.ticker
LEFT JOIN ytd y
    ON l.ticker = y.ticker
LEFT JOIN one_year o
    ON l.ticker = o.ticker