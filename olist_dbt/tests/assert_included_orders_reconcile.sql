-- Every order kept in the warehouse must have payments within 1.00 BRL of
-- items + freight (rule R3), so revenue from either side agrees.
select order_id, items_value, freight_value, payment_value
from {{ ref('fct_orders') }}
where abs(payment_value - (items_value + freight_value)) > 1.00
