import sys
from pathlib import Path

import pytest
from sqlalchemy import create_engine, text

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "pipeline"))
from load_raw import DEFAULT_DATA_DIR, TABLES, database_url  # noqa: E402


@pytest.fixture(scope="session")
def engine():
    eng = create_engine(database_url())
    try:
        with eng.connect() as con:
            con.execute(text("select 1"))
    except Exception as exc:  # pragma: no cover
        pytest.skip(f"PostgreSQL not reachable: {exc}")
    return eng


@pytest.fixture(scope="session")
def q(engine):
    """Run a query and return the first column of the first row."""
    def run(sql, **params):
        with engine.connect() as con:
            return con.execute(text(sql), params).scalar()
    return run
