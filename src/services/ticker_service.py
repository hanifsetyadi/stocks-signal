from db import conn
import yfinance as yf

def validate_ticker(symbol: str) -> bool:
    try:
        ticker = yf.Ticker(symbol.upper())
        currency = ticker.fast_info.get("currency")

        return currency is not None

    except Exception:
        return False

def add_ticker(ticker: str):
    if not validate_ticker(ticker):
        raise ValueError(f"Ticker '{ticker}' is invalid.")
    
    with conn.cursor() as cur:
        cur.execute(
            """
            INSERT INTO public.tracked_tickers (ticker)
            VALUES (%s)
            ON CONFLICT (ticker)
            DO UPDATE
            SET active = TRUE,
                updated_at = CURRENT_TIMESTAMP
            """,
            (ticker.upper(),),
        )

    conn.commit()
    
def deactivate_ticker(ticker: str):
    with conn.cursor as cur:
        cur.execute(
            """
            UPDATE tracked_tickers
            SET active = false
            WHERE ticker = (%s)
            """,
            (ticker.upper(),),
        )
        
def ticker_lookup():
    with conn.cursor() as cur:
        cur.execute(
        """
            select tt.ticker from public.tracked_tickers tt 
            where tt.active = true
        """
    )
        tickers = cur.fetchall()
    return tickers