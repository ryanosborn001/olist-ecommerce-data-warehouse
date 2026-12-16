-- The item fact must carry exactly the item revenue of the included orders.
with fact as (select sum(item_total) as v from {{ ref('fct_order_items') }}),
src as (
    select sum(i.price + i.freight_value) as v
    from {{ ref('stg_order_items') }} i
    join {{ ref('int_order_quality') }} q using (order_id)
    where q.exclusion_rule is null
)
select fact.v as fact_total, src.v as staging_total
from fact, src
where fact.v is distinct from src.v
