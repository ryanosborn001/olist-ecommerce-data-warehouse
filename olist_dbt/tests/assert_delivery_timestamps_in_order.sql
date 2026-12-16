-- Orders used for delivery metrics must be delivered after they were bought.
select order_id, delivery_days
from {{ ref('fct_orders') }}
where in_delivery_metrics and (delivery_days is null or delivery_days < 0)
