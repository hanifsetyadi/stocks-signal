WITH raw AS (
    SELECT * FROM {{ source('bronze', 'stock_prices') }}
),

row_numbered AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY ticker, date
               ORDER BY ingested_at DESC
           ) AS row_num
    FROM raw
),

deduped AS (
    SELECT * FROM row_numbered
    WHERE row_num = 1
),

cleaned AS (
    SELECT
        -- identifiers
        UPPER(TRIM(ticker))::VARCHAR(20)    AS ticker,
        date::DATE                          AS date,

        -- price columns
        open::NUMERIC(15, 2)                AS open,
        high::NUMERIC(15, 2)                AS high,
        low::NUMERIC(15, 2)                 AS low,
        close::NUMERIC(15, 2)               AS close,

        -- volume
        volume::BIGINT                      AS volume,

        -- audit
        ingested_at::TIMESTAMP              AS ingested_at

    FROM deduped

    WHERE ticker IS NOT NULL
      AND date IS NOT NULL
      AND close IS NOT NULL
      AND close > 0 
      AND open > 0
      AND high > 0
      AND low > 0
      AND volume >= 0 
      AND high >= low 
      AND high >= close 
      AND low <= close 
)

SELECT * FROM cleaned