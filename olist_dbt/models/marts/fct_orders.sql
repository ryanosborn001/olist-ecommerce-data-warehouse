{{ config(post_hook="{{ rls_by_order() }}") }}

-- Grain: one row per order. Orders excluded by rules R1 to R3 are left out.
select
    o.order_id,
    o.customer_id,
    to_char(o.purchased_at, 'YYYYMMDD')::int                as purchase_date_key,
    o.purchased_at,
    o.order_status,
    q.item_count,
    q.items_value,
    q.freight_value,
    q.payment_value,
    r.review_score,
    q.in_delivery_metrics,
    case when q.in_delivery_metrics then
        extract(epoch from o.delivered_to_customer_at - o.purchased_at) / 86400.0
    end::numeric(8, 2)                                      as delivery_days,
    case when q.in_delivery_metrics then
        extract(epoch from o.estimated_delivery_at - o.purchased_at) / 86400.0
    end::numeric(8, 2)                                      as promised_days,
    case when q.in_delivery_metrics then
        o.delivered_to_customer_at::date > o.estimated_delivery_at::date
    end                                                     as delivered_late
from {{ ref('stg_orders') }} o
join {{ ref('int_order_quality') }} q using (order_id)
left join {{ ref('stg_order_reviews') }} r using (order_id)
where q.exclusion_rule is null
