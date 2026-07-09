from db import conn

def add_ticker(ticker: str):
    with conn.cursor as cur:
        cur.execute(
            """
            INSERT INTO tracked_tickers (ticker)
            VALUES (%s)
            ON CONFLICT ticker
            DO NOTHING
            """,
            (ticker.upper(),),
        )
        
    conn.commit()