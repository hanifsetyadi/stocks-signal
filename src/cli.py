import click

from commands.ticker import ticker

@click.group()
def cli():
    """Stock Signal CLI"""
    pass

cli.add_command(ticker)

if __name__ == "__main__":
    cli()