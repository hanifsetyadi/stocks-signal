**Data Dictionary**

This document summarizes the dbt models found in `dbt_stock/models` grouped by layer (staging, silver, gold). It includes model purpose, grain, key columns, notable derived columns, sources, and tests (where declared).

**Staging**
- **Model**: `stg_stock_prices`
  - **File**: [dbt_stock/models/staging/stg_stock_prices.sql](dbt_stock/models/staging/stg_stock_prices.sql#L1)
  - **Description**: Cleaned and de-duplicated ingestion of raw `bronze.stock_prices`. Applies trimming/uppercasing of `ticker`, casts types, removes invalid or zero-priced rows, and keeps the latest ingest per (ticker, date).
  - **Grain**: One row per `ticker` + `date` (deduplicated by latest `ingested_at`).
  - **Key columns**: `ticker`, `date`
  - **Raw/OHLCV columns kept**: `open`, `high`, `low`, `close`, `volume`, `ingested_at`
  - **Source**: `source('bronze','stock_prices')` (declared in [dbt_stock/models/staging/schema.yml](dbt_stock/models/staging/schema.yml#L1))

**Silver**
- **Model**: `stock_silver`
  - **File**: [dbt_stock/models/silver/silver_stock_prices.sql](dbt_stock/models/silver/silver_stock_prices.sql#L1)
  - **Description**: Enriched stock price table with derived features and lookup enrichment from `dim_stock_lookup`. Filters out zero-volume rows and computes returns, spreads, moving averages, volatility, volume signals and 52-week levels.
  - **Grain**: One row per `ticker` per trading `date`.
  - **Key columns**: `ticker`, `date`
  - **Notable derived columns**:
    - `daily_return_pct`, `high_low_spread_pct`, `gap_open_pct`, `cumulative_return_pct`
    - Moving averages: `ma_7`, `ma_30`, `ma_90`
    - Volatility: `volatility_7d`, `volatility_30d`
    - Volume metrics: `volume_vs_30d_avg`, `is_volume_spike`
    - 52-week levels: `week_52_high`, `week_52_low`, `pct_from_52w_high`, `pct_from_52w_low`
    - Signal: `price_vs_ma30_signal`
  - **Source refs**: `ref('stg_stock_prices')`, `ref('dim_stock_lookup')` (seed/lookup)
  - **Declared docs**: Model description present in [dbt_stock/models/silver/schema.yml](dbt_stock/models/silver/schema.yml#L1)

**Gold**
The gold layer produces aggregated and dashboard-ready outputs. See each model below.

- **Model**: `gold_weekly_performance`
  - **File**: [dbt_stock/models/gold/gold_weekly_performance.sql](dbt_stock/models/gold/gold_weekly_performance.sql#L1)
  - **Description**: Weekly OHLCV aggregation per `ticker`. Produces one row per ticker per week and computes weekly return and a simple return-direction label used by dashboards.
  - **Grain**: One row per `ticker` per `week_start`.
  - **Key columns**: `ticker`, `week_start`
  - **Notable columns**: `open_week`, `close_week`, `high_week`, `low_week`, `total_volume_week`, `avg_volume_week`, `max_volatility_week`, `volume_spike_days`, `trading_days_count`, `weekly_return_pct`, `weekly_return_direction`
  - **Tests / constraints**: Declared unique constraint on `ticker || '-' || week_start::text` in [dbt_stock/models/gold/schema.yml](dbt_stock/models/gold/schema.yml#L1).

- **Model**: `gold_monthly_sector_performance`
  - **File**: [dbt_stock/models/gold/gold_monthly_sector_performance.sql](dbt_stock/models/gold/gold_monthly_sector_performance.sql#L1)
  - **Description**: Monthly sector-level aggregation summarizing average/min/max returns, best/worst tickers, volume and percent of tickers with positive monthly returns.
  - **Grain**: One row per `sector` per `month_start`.
  - **Key columns**: `sector`, `month_start`
  - **Notable columns**: `avg_return_pct`, `max_return_pct`, `min_return_pct`, `best_ticker`, `worst_ticker`, `total_avg_volume`, `avg_volatility`, `ticker_count`, `pct_tickers_positive`, `sector_rank_by_return`
  - **Tests / constraints**: Declared unique constraint on `sector || '-' || month_start::text` and `pct_tickers_positive` accepted range 0–100 in [dbt_stock/models/gold/schema.yml](dbt_stock/models/gold/schema.yml#L1).

- **Model**: `gold_daily_top_movers`
  - **File**: [dbt_stock/models/gold/gold_daily_top_movers.sql](dbt_stock/models/gold/gold_daily_top_movers.sql#L1)
  - **Description**: Returns top 3 gainers and top 3 losers per trading day (max 6 rows per day). Used for daily widgets and alerts.
  - **Grain**: Up to 6 rows per `date` (3 gainers + 3 losers)
  - **Key columns**: `date`, `ticker`, `rank`
  - **Notable columns**: `daily_return_pct`, `high_low_spread_pct`, `is_volume_spike`, `mover_type` (`gainer`/`loser`), `rank`
  - **Tests / constraints**: Column tests declared in [dbt_stock/models/gold/schema.yml](dbt_stock/models/gold/schema.yml#L1) (e.g., `rank` accepted range 1–3, `mover_type` accepted values `gainer`/`loser`).

- **Model**: `gold_ticker_summary`
  - **File**: [dbt_stock/models/gold/gold_ticker_summary.sql](dbt_stock/models/gold/gold_ticker_summary.sql#L1)
  - **Description**: Snapshot summary per ticker (one row per ticker) for overview dashboards and scorecards. Merges latest values with historical stats such as win rate, average volume, volatility and date range.
  - **Grain**: One row per `ticker`.
  - **Key columns**: `ticker`
  - **Notable columns**: `latest_close`, `latest_date`, `ma_7`, `ma_30`, `ma_90`, `return_1y_pct`, `return_ytd_pct`, `return_all_time_pct`, `avg_daily_volume`, `latest_volume`, `win_rate_pct`, `avg_volatility`, `max_volatility_ever`, `data_start_date`, `data_end_date`
  - **Tests / constraints**: `ticker` declared `not_null` and `unique` in [dbt_stock/models/gold/schema.yml](dbt_stock/models/gold/schema.yml#L1); `win_rate_pct` has accepted range 0–100.

Notes:
- The staging source points to the physical Bronze table: see [dbt_stock/models/staging/schema.yml](dbt_stock/models/staging/schema.yml#L1).
- `stock_silver` depends on `stg_stock_prices` and a lookup `dim_stock_lookup` (seed). The gold models all depend on `silver_stock_prices`.
- For column-level documentation or additional tests, consider adding `columns:` blocks in the `schema.yml` files under `dbt_stock/models/silver/` and `dbt_stock/models/staging/`.

If you want, I can:
- add more detailed column descriptions gathered from the SQL (type and nullability),
- include the `dim_stock_lookup` seed documentation, or
- format this as an HTML or CSV export.
