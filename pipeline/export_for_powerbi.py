"""Export the mart tables to powerbi/data/*.csv for Power BI (Get data > Text/CSV)."""
import sys
from pathlib import Path

import pandas as pd
from sqlalchemy import create_engine, text

from load_raw import database_url

TABLES = ["dim_date", "dim_customer", "dim_seller", "dim_product", "fct_order_items", "fct_orders"]
OUT = Path(__file__).resolve().parents[1] / "powerbi" / "data"


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    engine = create_engine(database_url())
    for t in TABLES:
        with engine.connect() as con:
            df = pd.read_sql(text(f"select * from marts.{t}"), con)
        df.to_csv(OUT / f"{t}.csv", index=False)
        print(f"{t:<18}{len(df):>9,} rows")
    return 0


if __name__ == "__main__":
    sys.exit(main())
