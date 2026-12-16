{{ config(post_hook="{{ rls_by_seller() }}") }}

-- Grain: one row per order item. Orders excluded by rules R1 to R3 are left out.
select
    i.order_id,
    i.order_item_id,
    o.customer_id,
    i.seller_id,
    i.product_id,
    to_char(o.purchased_at, 'YYYYMMDD')::int                as purchase_date_key,
    o.purchased_at,
    o.order_status,
    i.shipping_limit_at,
    o.delivered_to_carrier_at,
    i.price,
    i.freight_value,
    i.price + i.freight_value                               as item_total,
    q.in_delivery_metrics,
    case when q.in_delivery_metrics
         then o.delivered_to_carrier_at > i.shipping_limit_at end    as shipped_late_by_seller
from {{ ref('stg_order_items') }} i
join {{ ref('stg_orders') }} o using (order_id)
join {{ ref('int_order_quality') }} q using (order_id)
where q.exclusion_rule is null
