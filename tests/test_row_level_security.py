"""Row-level security: each role sees only its own region's data.

Run after `dbt build`. The tests switch role with SET ROLE inside a
transaction, so they need a superuser connection (the Postgres.app default).
"""
import pytest
from sqlalchemy import text

MANAGERS = {
    "manager_southeast": "Southeast",
    "manager_south": "South",
    "manager_northeast": "Northeast",
    "manager_central_west": "Central-West",
    "manager_north": "North",
}


def as_role(engine, role, sql):
    with engine.connect() as con:
        con.execute(text(f"set role {role}"))
        value = con.execute(text(sql)).scalar()
        con.execute(text("reset role"))
        return value


def test_head_office_sees_everything(engine, q):
    for table in ["marts.dim_seller", "marts.fct_order_items", "marts.fct_orders"]:
        assert as_role(engine, "head_office", f"select count(*) from {table}") == q(f"select count(*) from {table}")


@pytest.mark.parametrize("role,region", MANAGERS.items())
def test_manager_sees_only_own_region(engine, role, region):
    other = as_role(engine, role, f"select count(*) from marts.dim_seller where region <> '{region}'")
    own = as_role(engine, role, "select count(*) from marts.dim_seller")
    assert other == 0 and own > 0
    leaked = as_role(engine, role, f"""
        select count(*) from marts.fct_order_items f
        join marts.dim_seller s using (seller_id) where s.region <> '{region}'""")
    assert leaked == 0


@pytest.mark.parametrize("role,region", MANAGERS.items())
def test_manager_item_count_matches_region(engine, q, role, region):
    expected = q(f"""select count(*) from marts.fct_order_items f
                     join marts.dim_seller s using (seller_id) where s.region = '{region}'""")
    assert as_role(engine, role, "select count(*) from marts.fct_order_items") == expected


def test_regions_partition_all_items(engine, q):
    total = sum(as_role(engine, r, "select count(*) from marts.fct_order_items") for r in MANAGERS)
    assert total == q("select count(*) from marts.fct_order_items")


def test_unknown_role_sees_nothing(engine):
    with engine.connect() as con:
        con.execute(text("do $$ begin if not exists (select from pg_roles where rolname = 'rls_probe') "
                         "then create role rls_probe nologin; end if; end $$"))
        # Same table privileges as the real roles, but no row in region_access.
        con.execute(text("grant usage on schema marts, staging to rls_probe; "
                         "grant select on marts.dim_seller, marts.fct_order_items, "
                         "staging.region_access to rls_probe"))
        con.commit()
    assert as_role(engine, "rls_probe", "select count(*) from marts.fct_order_items") == 0
