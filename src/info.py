import yfinance as yf
import pandas as pd
import os
import click
from services.ticker_service import ticker_lookup

def getinfo():
    # TICKERS = [
    # "MSFT", "AAPL", "NVDA", "GOOG", "AMZN", "META", "AVGO", "AMD", "ORCL", "CRM",
    # "JPM", "BAC", "WFC", "GS", "MS", "V", "MA", "BRK-B", "BLK", "AXP",
    # "LLY", "JNJ", "UNH", "PFE", "MRK", "ABBV", "TMO", "ABT", "ISRG", "DHR",
    # "WMT", "COST", "HD", "MCD", "NKE", "SBUX", "PG", "KO", "PEP", "DIS",
    # "XOM", "CVX", "COP", "SLB", "EOG", "MPC", "PSX", "OXY", "KMI", "DVN",
    # "BBCA.JK", "BBRI.JK", "BMRI.JK", "BBNI.JK", "TLKM.JK", "ASII.JK",
    # "ICBP.JK", "INDF.JK", "UNVR.JK", "GOTO.JK", "AMRT.JK", "CPIN.JK",
    # "ADRO.JK", "ITMG.JK", "MDKA.JK", "ANTM.JK", "PGAS.JK", "EXCL.JK",
    # "SMGR.JK", "KLBF.JK"
    # ]
    
    tickers = ticker_lookup()

    all_data = []

    for ticker in tickers:
        ticker = ticker[0]
        t = yf.Ticker(ticker)
        info = t.info

        data = {
            "Ticker": ticker,
            "Sector": info.get("sector"),
            "Industry": info.get("industry"),
            "Market Cap": info.get("marketCap"),
            "Currency": info.get("currency"),
            "Exchange": info.get("exchange")
        }

        all_data.append(data)
        
    df = pd.DataFrame(all_data)
    
    # os.makedirs("../data/lookup", exist_ok=True)
    df.to_csv("../dbt_stock/seeds/dim_stock_lookup.csv", replace=True)
    
    
if __name__ == "__main__":
    getinfo()