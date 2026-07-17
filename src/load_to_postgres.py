import duckdb
import psycopg2
from sqlalchemy import create_engine, text
import pandas as pd
import os
from dotenv import load_dotenv

load_dotenv()

DB_USER = os.getenv("DB_USER", "postgres")
DB_PASSWORD = os.getenv("DB_PASSWORD")
DB_HOST = os.getenv("DB_HOST", "localhost")
DB_PORT = os.getenv("DB_PORT", "5432")
DB_NAME = os.getenv("DB_NAME", "stock")
schema = "bronze"

PG_CONN = f"postgresql://{DB_USER}:{DB_PASSWORD}@{DB_HOST}:{DB_PORT}/{DB_NAME}"
print(PG_CONN)
engine = create_engine(PG_CONN)

def load_to_postgres():
    try: 
        con = duckdb.connect()
    except Exception as e:
        print("Failed to establish a connection to the database.")
        raise e

    try:
        with engine.connect() as connection:
            connection.execute(text(f"CREATE SCHEMA IF NOT EXISTS {schema};"))
            connection.commit()
        print(f"{schema} schema is ready")
    except Exception as e:
        print(f"Failed to create schema: {e}")
        raise e

    df = con.execute("""
        SELECT * FROM read_parquet(
            '../data/bronze/stock_prices/**/*.parquet',
            hive_partitioning = true
        )
    """).df()

    df = df.sort_values("ingested_at", ascending=False)
    df = df.drop_duplicates(subset=["ticker", "date"], keep="first")

    df.to_sql(
        name="stock_prices",
        schema=schema,
        con=engine,
        if_exists="append",
        index=False,
        method="multi",
        chunksize=10000
    )

    print(f"Loaded {len(df):,} rows to PostgreSQL {schema}.stock_prices")

if __name__ == "__main__":
    load_to_postgres()