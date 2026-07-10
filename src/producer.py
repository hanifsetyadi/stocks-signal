import yfinance as yf
import pandas as pd
from kafka import KafkaProducer
from datetime import datetime, timezone
import json, time
from db import conn

producer = KafkaProducer(
    bootstrap_servers="localhost:9092",
    value_serializer= lambda v: json.dumps(v).encode("utf-8"),
    key_serializer= lambda k: k.encode("utf-8"),
)


with conn.cursor() as cur:
    cur.execute(
        """
            select tt.ticker from public.tracked_tickers tt 
            where tt.active = true
        """
    )
    tickers = cur.fetchall()

# TICKERS = [
#     "MSFT", "AAPL", "NVDA", "GOOG", "AMZN", "META", "AVGO", "AMD", "ORCL", "CRM",
#     "JPM", "BAC", "WFC", "GS", "MS", "V", "MA", "BRK-B", "BLK", "AXP",
#     "LLY", "JNJ", "UNH", "PFE", "MRK", "ABBV", "TMO", "ABT", "ISRG", "DHR",
#     "WMT", "COST", "HD", "MCD", "NKE", "SBUX", "PG", "KO", "PEP", "DIS",
#     "XOM", "CVX", "COP", "SLB", "EOG", "MPC", "PSX", "OXY", "KMI", "DVN",
#     "BBCA.JK", "BBRI.JK", "BMRI.JK", "BBNI.JK", "TLKM.JK", "ASII.JK",
#     "ICBP.JK", "INDF.JK", "UNVR.JK", "GOTO.JK", "AMRT.JK", "CPIN.JK",
#     "ADRO.JK", "ITMG.JK", "MDKA.JK", "ANTM.JK", "PGAS.JK", "EXCL.JK",
#     "SMGR.JK", "KLBF.JK"
# ]

def fetch_and_stream():
    for ticker in tickers:
        ticker = ticker[0]
        df = yf.download(ticker, start="2023-01-01", end="2025-12-31", auto_adjust=True)
        
        df.columns = df.columns.get_level_values(0)
        df.reset_index(inplace=True)

        for _, row in df.iterrows():
            message = {
                "ticker": ticker,
                "date": str(row["index"].date()),
                "open": round(float(row["Open"]), 2),
                "high": round(float(row["High"]), 2),
                "low": round(float(row["Low"]), 2),
                "close": round(float(row["Close"]), 2),
                "volume": int(row["Volume"]),
                "ingested_at": datetime.now(timezone.utc).isoformat(),
            }
            producer.send(
                topic="stock_prices",
                key=ticker,
                value=message,
            )
            
            # print(f"Sent: {ticker} | {message['date']} | close={message['close']}")
            print(f"Sent: {message}")
            time.sleep(0.02)
    producer.flush()
    
if __name__ == "__main__":
    fetch_and_stream()