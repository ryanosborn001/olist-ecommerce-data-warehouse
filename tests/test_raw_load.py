"""Checks on the raw layer written by pipeline/load_raw.py."""
import pandas as pd
import pytest

from conftest import DEFAULT_DATA_DIR, TABLES

# table -> columns that together identify a row
KEYS = {
    "orders": ["order_id"],
    "customers": ["customer_id"],
    "sellers": ["seller_id"],
    "products": ["product_id"],
    "order_items": ["order_id", "order_item_id"],
    "order_payments": ["order_id", "payment_sequential"],
    "category_translation": ["product_category_name"],
}


@pytest.mark.parametrize("table", TABLES)
def test_row_count_matches_file(table, q):
    rows_in_file = len(pd.read_csv(DEFAULT_DATA_DIR / TABLES[table], dtype=str, usecols=[0]))
    assert q(f'select count(*) from raw."{table}"') == rows_in_file


@pytest.mark.parametrize("table", TABLES)
def test_audit_recorded(table, q):
    assert q("select rows_read = rows_loaded from raw.load_audit where table_name = :t", t=table)


@pytest.mark.parametrize("table,cols", KEYS.items())
def test_key_not_null(table, cols, q):
    cond = " or ".join(f'"{c}" is null' for c in cols)
    assert q(f'select count(*) from raw."{table}" where {cond}') == 0


@pytest.mark.parametrize("table,cols", KEYS.items())
def test_key_unique(table, cols, q):
    c = ", ".join(f'"{x}"' for x in cols)
    assert q(f'select count(*) from (select {c} from raw."{table}" group by {c} having count(*) > 1) d') == 0


@pytest.mark.parametrize("table,column", [
    ("orders", "order_purchase_timestamp"),
    ("orders", "order_estimated_delivery_date"),
    ("order_items", "shipping_limit_date"),
])
def test_timestamps_parse(table, column, q):
    bad = q(f"""select count(*) from raw."{table}"
                where "{column}" is null or "{column}" !~ '^\\d{{4}}-\\d{{2}}-\\d{{2}} \\d{{2}}:\\d{{2}}:\\d{{2}}$'""")
    assert bad == 0


@pytest.mark.parametrize("table,column", [
    ("order_items", "price"), ("order_items", "freight_value"), ("order_payments", "payment_value"),
])
def test_money_is_numeric(table, column, q):
    assert q(f"""select count(*) from raw."{table}" where "{column}" !~ '^\\d+(\\.\\d+)?$'""") == 0


def test_review_scores_in_range(q):
    assert q("select count(*) from raw.order_reviews where review_score not in ('1','2','3','4','5')") == 0


def test_items_reference_known_orders(q):
    assert q("""select count(*) from raw.order_items i
                left join raw.orders o using (order_id) where o.order_id is null""") == 0
