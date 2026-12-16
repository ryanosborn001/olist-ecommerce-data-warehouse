-- One row per order with every data-quality check, and the documented
-- exclusion rule (if any) that keeps the order out of the sales facts.
--
-- Exclusion rules (applied in order, first match wins):
--   R1 no_items            order has no order_items rows (mostly unavailable / cancelled)
--   R2 no_payment          order has no payment rows
--   R3 payment_mismatch    payments differ from items + freight by more than 1.00 BRL
-- Delivery rules (order stays in sales facts, but not in delivery metrics):
--   D1 delivered status without a customer delivery date
--   D2 delivery timestamps out of order (delivered before purchase, or
--      handed to carrier before purchase)
with items as (
    select order_id, count(*) as item_count,
           sum(price) as items_value, sum(freight_value) as freight_value
    from {{ ref('stg_order_items') }}
    group by 1
),
payments as (
    select order_id, sum(payment_value) as payment_value, count(*) as payment_count
    from {{ ref('stg_order_payments') }}
    group by 1
)
select
    o.order_id,
    o.order_status,
    coalesce(i.item_count, 0)                                   as item_count,
    i.items_value,
    i.freight_value,
    p.payment_value,
    p.payment_value - (i.items_value + i.freight_value)         as payment_difference,
    i.order_id is null                                          as no_items,
    p.order_id is null                                          as no_payment,
    abs(p.payment_value - (i.items_value + i.freight_value)) > 1.00
                                                                as payment_mismatch,
    o.order_status = 'delivered' and o.delivered_to_customer_at is null
                                                                as delivered_without_date,
    coalesce(o.delivered_to_customer_at < o.purchased_at, false)
        or coalesce(o.delivered_to_carrier_at < o.purchased_at, false)
                                                                as timestamps_out_of_order,
    case
        when i.order_id is null then 'R1 no_items'
        when p.order_id is null then 'R2 no_payment'
        when abs(p.payment_value - (i.items_value + i.freight_value)) > 1.00
            then 'R3 payment_mismatch'
    end                                                         as exclusion_rule,
    o.order_status = 'delivered'
        and o.delivered_to_customer_at is not null
        and not (coalesce(o.delivered_to_customer_at < o.purchased_at, false)
                 or coalesce(o.delivered_to_carrier_at < o.purchased_at, false))
                                                                as in_delivery_metrics
from {{ ref('stg_orders') }} o
left join items i using (order_id)
left join payments p using (order_id)
