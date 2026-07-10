import click

from services.ticker_service import add_ticker


@click.group()
def ticker():
    """Manage tracked tickers."""
    pass


@ticker.command()
@click.argument("symbol")
def add(symbol):
    """Add a ticker."""

    try:
        add_ticker(symbol)

        click.secho(
            f"Ticker '{symbol.upper()}' added successfully.",
            fg="green",
        )

    except ValueError as e:
        click.secho(str(e), fg="red")