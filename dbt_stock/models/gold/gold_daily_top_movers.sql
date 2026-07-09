-- =============================================================
-- gold_daily_top_movers.sql
-- Layer   : Gold
-- Source  : silver.silver_stock_prices
-- Purpose : Top 3 gainer dan top 3 loser setiap hari trading
-- Grain   : max 6 rows per hari (3 gainer + 3 loser)
-- Dashboard use: widget "Hari ini" di dashboard, alert trigger
-- =============================================================

WITH ranked AS (
    SELECT
        date,
        ticker,
        sector,
        close,
        volume,
        daily_return_pct,
        high_low_spread_pct,
        is_volume_spike,

        RANK() OVER (
            PARTITION BY date
            ORDER BY daily_return_pct DESC
        )                                       AS gainer_rank,

        RANK() OVER (
            PARTITION BY date
            ORDER BY daily_return_pct ASC
        )                                       AS loser_rank

    FROM {{ ref('silver_stock_prices') }}

    WHERE daily_return_pct IS NOT NULL
),

gainers AS (
    SELECT
        date,
        ticker,
        sector,
        close,
        volume,
        daily_return_pct,
        high_low_spread_pct,
        is_volume_spike,
        gainer_rank                             AS rank,
        'gainer'                                AS mover_type
    FROM ranked
    WHERE gainer_rank <= 3
),

losers AS (
    SELECT
        date,
        ticker,
        sector,
        close,
        volume,
        daily_return_pct,
        high_low_spread_pct,
        is_volume_spike,
        loser_rank                              AS rank,
        'loser'                                 AS mover_type
    FROM ranked
    WHERE loser_rank <= 3
)

SELECT * FROM gainers
UNION ALL
SELECT * FROM losers
ORDER BY date DESC, mover_type, rank
