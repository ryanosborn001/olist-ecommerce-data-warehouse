-- Every source order lands in exactly one place: the fact, or an exclusion rule.
select o.order_id
from {{ ref('stg_orders') }} o
left join {{ ref('fct_orders') }} f using (order_id)
left join {{ ref('int_order_quality') }} q using (order_id)
where (f.order_id is null) = (q.exclusion_rule is null)
