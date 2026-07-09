WITH source AS (
    SELECT *
    FROM {{ ref('stg_stock_prices') }}
    WHERE volume > 0
),

lookup as (
    select *
    FROM {{ ref('dim_stock_lookup') }}
),

base AS (
    SELECT *
    FROM source s
    LEFT JOIN lookup l
    USING (ticker)
),

with_returns AS (
    SELECT
        *,
        ROUND(
            (close - LAG(close) OVER w) / NULLIF(LAG(close) OVER w, 0) * 100,
        4) AS daily_return_pct,

        ROUND(
            (high - low) / NULLIF(low, 0) * 100,
        4) AS high_low_spread_pct,

        ROUND(
            (open - LAG(close) OVER w) / NULLIF(LAG(close) OVER w, 0) * 100,
        4) AS gap_open_pct,

        ROUND(
            (close - FIRST_VALUE(close) OVER w) / NULLIF(FIRST_VALUE(close) OVER w, 0) * 100,
        4) AS cumulative_return_pct

    FROM base
    WINDOW w AS (PARTITION BY ticker ORDER BY date)
),

with_ma AS (
    SELECT
        *,

        ROUND(AVG(close) OVER (
            PARTITION BY ticker ORDER BY date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ), 2) AS ma_7,

        ROUND(AVG(close) OVER (
            PARTITION BY ticker ORDER BY date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ), 2) AS ma_30,

        ROUND(AVG(close) OVER (
            PARTITION BY ticker ORDER BY date
            ROWS BETWEEN 89 PRECEDING AND CURRENT ROW
        ), 2) AS ma_90

    FROM with_returns
),

with_volatility AS (
    SELECT
        *,
        ROUND(STDDEV(daily_return_pct) OVER (
            PARTITION BY ticker ORDER BY date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ), 4) AS volatility_7d,

        ROUND(STDDEV(daily_return_pct) OVER (
            PARTITION BY ticker ORDER BY date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ), 4) AS volatility_30d,

        ROUND(
            volume / NULLIF(
                AVG(volume) OVER (
                    PARTITION BY ticker ORDER BY date
                    ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
                ), 0
            ), 2
        ) AS volume_vs_30d_avg,

        MAX(close) OVER (
            PARTITION BY ticker ORDER BY date
            ROWS BETWEEN 251 PRECEDING AND CURRENT ROW
        ) AS week_52_high,

        MIN(close) OVER (
            PARTITION BY ticker ORDER BY date
            ROWS BETWEEN 251 PRECEDING AND CURRENT ROW
        ) AS week_52_low

    FROM with_ma
),

with_signals AS (
    SELECT
        *,
        CASE
            WHEN volume_vs_30d_avg > 2.0 THEN TRUE
            ELSE FALSE
        END AS is_volume_spike,

        CASE
            WHEN close > ma_30 THEN 'above'
            WHEN close < ma_30 THEN 'below'
            ELSE 'at'
        END AS price_vs_ma30_signal,

        ROUND(
            (close - week_52_high) / NULLIF(week_52_high, 0) * 100,
        2) AS pct_from_52w_high,

        ROUND(
            (close - week_52_low) / NULLIF(week_52_low, 0) * 100,
        2) AS pct_from_52w_low

    FROM with_volatility
)

SELECT
    ticker,
    date,
    sector,
    industry,

    -- Raw OHLCV (tetap disimpan di Silver sebagai referensi)
    open,
    high,
    low,
    close,
    volume,

    -- Return & Spread
    daily_return_pct,
    high_low_spread_pct,
    gap_open_pct,
    cumulative_return_pct,

    -- Moving Average
    ma_7,
    ma_30,
    ma_90,

    -- Volatility
    volatility_7d,
    volatility_30d,

    -- Volume Analysis
    volume_vs_30d_avg,
    is_volume_spike,

    -- Price Levels
    week_52_high,
    week_52_low,
    pct_from_52w_high,
    pct_from_52w_low,

    -- Signals
    price_vs_ma30_signal,

    -- Audit
    ingested_at

FROM with_signals
