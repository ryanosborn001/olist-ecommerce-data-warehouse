{#
  Row-level security in PostgreSQL.

  Each database role sees only the sellers in the regions listed for it in the
  seed region_access (head_office has region 'ALL'). The rule is declared once,
  on dim_seller, and the facts inherit it: an order item is visible only if its
  seller is visible, and an order only if at least one of its items is visible.
  Policies are re-applied after every build because dbt recreates the tables.
#}

{% macro rls_roles() %}
    {{ return(['head_office', 'manager_southeast', 'manager_south', 'manager_northeast',
               'manager_central_west', 'manager_north']) }}
{% endmacro %}

{% macro create_rls_roles() %}
    {% for r in rls_roles() %}
    do $$ begin
        if not exists (select from pg_roles where rolname = '{{ r }}') then
            create role {{ r }} nologin;
        end if;
    end $$;
    {% endfor %}
{% endmacro %}

{% macro grant_schema_usage() %}
    {% for r in rls_roles() %}
    grant usage on schema staging, marts to {{ r }};
    {% endfor %}
{% endmacro %}

{% macro apply_policy(using_sql) %}
    alter table {{ this }} enable row level security;
    drop policy if exists region_access on {{ this }};
    create policy region_access on {{ this }} for select using ({{ using_sql }});
{% endmacro %}

{% macro rls_dim_seller() %}
    {{ apply_policy("exists (select 1 from " ~ ref('region_access') ~ " a
                     where a.role_name = current_user and a.region in (" ~ this ~ ".region, 'ALL'))") }}
{% endmacro %}

{% macro rls_by_seller() %}
    {{ apply_policy("seller_id in (select seller_id from " ~ ref('dim_seller') ~ ")") }}
{% endmacro %}

{% macro rls_by_order() %}
    {{ apply_policy("exists (select 1 from " ~ ref('fct_order_items') ~ " i where i.order_id = " ~ this ~ ".order_id)") }}
{% endmacro %}
