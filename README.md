# ETL Pipeline Design: Stock Signal

## Overview
Stock Signal is a monthly ETL pipeline for Indonesian and US stock data. The project extracts historical price data from `yfinance`, streams it through a Kafka-compatible local Redpanda service, processes it with Spark, stores parquet files in bronze storage, and loads cleaned data into PostgreSQL.

## Pipeline
### 1. Extract
- Source: `yfinance`
- Uses ticker list from the tracked tickers table in PostgreSQL
- Downloads daily stock history for each tracked ticker

### 2. Transform
- Spark consumer reads Kafka messages from Redpanda
- Parses JSON into structured rows
- Adds partition fields and filters invalid rows
- Writes output as parquet files under `data/bronze/stock_prices/`
- dbt runs models in `dbt_stock` to build the silver and gold layers

### 3. Load
- DuckDB reads parquet data from bronze storage
- Removes duplicate rows by ticker and date
- Loads cleaned rows into PostgreSQL schema `bronze.stock_prices`

### dbt transformations
- `stg_stock_prices` cleans and deduplicates raw bronze data
- `silver_stock_prices` enriches prices with returns, moving averages, volatility, volume signals, 52-week levels, and sector/industry lookup values
- `gold_daily_top_movers` identifies the top 3 gainers and top 3 losers per trading day
- `gold_weekly_performance` aggregates weekly OHLCV metrics per ticker and computes weekly returns and direction
- `gold_monthly_sector_performance` aggregates monthly sector performance, best/worst tickers, average volume, and percent of positive tickers
- `gold_ticker_summary` creates one-row-per-ticker snapshots with latest price, moving averages, returns, volume, volatility, and win rate

### 4. Orchestration
- Tool: Apache Airflow
- DAG: `stock_pipeline_dag`
- Schedule: first day of every month at 01:00
- Task order: producer -> Spark consumer -> load to PostgreSQL

### 5. Current architecture
- `redpanda` simulates Kafka streaming
- `postgres` stores data and tracked tickers
- `airflow-webserver` and `airflow-scheduler` run the monthly DAG
- `dbt_stock` contains dbt models and a stock metadata seed file

### 6. Area for improvement
The Learning Process & Challenge: As a way to learn and get hands-on experience with the Kafka/Redpanda ecosystem and streaming mechanics, I intentionally integrated Redpanda into this project. However, looking at the current architecture, utilizing a streaming platform is admittedly overengineered for processing standard, static yfinance batch data.

The Solution (Next Steps): To transition this from a learning proof-of-concept into a production-grade architecture where Redpanda actually shines, the next phase will pivot into a real-time alerting and monitoring system:

- Connect to a live WebSocket market feed (utilizing yfinance real-time updates or similar live financial APIs) instead of static batch APIs to fully justify the streaming pipeline.
- Implement an instant notification engine (Email/Messages) triggered by real-time stream processing when significant emitent movements occur.

## Prerequisites
- Python 3.13 or newer
- Docker and Docker Compose
- Git
- Network access to fetch `yfinance` data

## Setup
1. Clone the repository.
2. Copy the environment example:
   - `cp .env.example .env`
3. Start required services:
   - `docker compose up -d`
4. Create and activate a Python virtual environment:
   - `python -m venv .venv`
   - On Windows: `.venv\\Scripts\\activate`
   - On macOS/Linux: `source .venv/bin/activate`
5. Install `uv` and project dependencies:
   - `pip install uv`
   - `uv install`

## How to run
- Start all services with Docker Compose:
  - `docker compose up -d`
- Open the Airflow UI at `http://localhost:8080`
- Trigger the DAG `stock_market_taskflow_pipeline` in Airflow
- Run dbt models after the load step:
  - `uv run dbt -- run --project-dir dbt_stock`

### Run manually
- `python src/producer.py`
- `python src/consumer.py`
- `python src/load_to_postgres.py`
- `python src/info.py` to refresh `dbt_stock/seeds/dim_stock_lookup.csv`
- `uv run dbt -- run --project-dir dbt_stock` to build silver/gold models

## Notes
- The project is designed for monthly reporting and local development.
- The current architecture uses a simulation of streaming; real-time alerting is a planned improvement.
