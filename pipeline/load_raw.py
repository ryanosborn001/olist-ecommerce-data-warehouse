"""Load the nine Olist CSV files into the `raw` schema of PostgreSQL.

Every column is loaded as text, exactly as it appears in the file, so the raw
layer is a faithful copy of the source. Typing, cleaning and business rules
all happen later in dbt. Each load is recorded in raw.load_audit (file, rows
read, rows loaded, file checksum, time) so tests can reconcile the database
with the files.

Usage:
    python pipeline/load_raw.py                 # reads data/raw/*.csv
    python pipeline/load_raw.py --data-dir path
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import io
import os
import sys
import time
from pathlib import Path

import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine

# table name in the raw schema -> source file
TABLES: dict[str, str] = {
    "customers": "olist_customers_dataset.csv",
    "geolocation": "olist_geolocation_dataset.csv",
    "orders": "olist_orders_dataset.csv",
    "order_items": "olist_order_items_dataset.csv",
    "order_payments": "olist_order_payments_dataset.csv",
    "order_reviews": "olist_order_reviews_dataset.csv",
    "products": "olist_products_dataset.csv",
    "sellers": "olist_sellers_dataset.csv",
    "category_translation": "product_category_name_translation.csv",
}

DEFAULT_DATA_DIR = Path(__file__).resolve().parents[1] / "data" / "raw"


def database_url() -> str:
    """Build the connection URL from the standard libpq environment variables."""
    if os.environ.get("OLIST_DB_URL"):
        return os.environ["OLIST_DB_URL"]
    user = os.environ.get("PGUSER") or os.environ.get("USER", "postgres")
    password = os.environ.get("PGPASSWORD", "")
    host = os.environ.get("PGHOST", "localhost")
    port = os.environ.get("PGPORT", "5432")
    db = os.environ.get("PGDATABASE", "olist")
    auth = f"{user}:{password}@" if password else f"{user}@"
    return f"postgresql+psycopg2://{auth}{host}:{port}/{db}"


def md5(path: Path) -> str:
    h = hashlib.md5()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def read_csv(path: Path) -> pd.DataFrame:
    """Read a source file as text. Empty fields become NULL; nothing else changes."""
    df = pd.read_csv(path, dtype=str, keep_default_na=False, encoding="utf-8-sig")
    df.columns = [c.strip() for c in df.columns]
    return df.replace({"": None})


def copy_frame(engine: Engine, schema: str, table: str, df: pd.DataFrame) -> None:
    """Replace schema.table with the frame, using COPY for speed."""
    cols = ", ".join(f'"{c}" text' for c in df.columns)
    buf = io.StringIO()
    df.to_csv(buf, index=False, header=False, quoting=csv.QUOTE_MINIMAL, na_rep="\\N")
    buf.seek(0)
    raw = engine.raw_connection()
    try:
        with raw.cursor() as cur:
            cur.execute(f'DROP TABLE IF EXISTS {schema}."{table}" CASCADE')
            cur.execute(f'CREATE TABLE {schema}."{table}" ({cols})')
            cur.copy_expert(
                f"COPY {schema}.\"{table}\" FROM STDIN WITH (FORMAT csv, NULL '\\N')", buf
            )
        raw.commit()
    finally:
        raw.close()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--data-dir", type=Path, default=DEFAULT_DATA_DIR)
    args = parser.parse_args(argv)

    missing = [f for f in TABLES.values() if not (args.data_dir / f).exists()]
    if missing:
        print(f"Missing files in {args.data_dir}: {', '.join(missing)}", file=sys.stderr)
        print("Download the dataset first (see README, 'Get the data').", file=sys.stderr)
        return 1

    engine = create_engine(database_url())
    with engine.begin() as con:
        con.execute(text("CREATE SCHEMA IF NOT EXISTS raw"))
        con.execute(text("""
            CREATE TABLE IF NOT EXISTS raw.load_audit (
                table_name   text PRIMARY KEY,
                source_file  text NOT NULL,
                file_md5     text NOT NULL,
                rows_read    integer NOT NULL,
                rows_loaded  integer NOT NULL,
                loaded_at    timestamptz NOT NULL DEFAULT now()
            )"""))

    print(f"{'table':<22}{'rows':>10}{'seconds':>9}")
    for table, file in TABLES.items():
        path = args.data_dir / file
        start = time.time()
        df = read_csv(path)
        df["_source_file"] = file
        copy_frame(engine, "raw", table, df)
        with engine.begin() as con:
            loaded = con.execute(text(f'SELECT count(*) FROM raw."{table}"')).scalar_one()
            con.execute(text("""
                INSERT INTO raw.load_audit (table_name, source_file, file_md5, rows_read, rows_loaded)
                VALUES (:t, :f, :m, :r, :l)
                ON CONFLICT (table_name) DO UPDATE SET
                    source_file = EXCLUDED.source_file, file_md5 = EXCLUDED.file_md5,
                    rows_read = EXCLUDED.rows_read, rows_loaded = EXCLUDED.rows_loaded,
                    loaded_at = now()"""),
                {"t": table, "f": file, "m": md5(path), "r": len(df), "l": loaded})
        if loaded != len(df):
            print(f"{table}: read {len(df)} rows but loaded {loaded}", file=sys.stderr)
            return 1
        print(f"{table:<22}{loaded:>10,}{time.time() - start:>9.1f}")
    print("raw layer loaded")
    return 0


if __name__ == "__main__":
    sys.exit(main())
