-- How many orders each documented rule affects (shown in the README).
with q as (select * from {{ ref('int_order_quality') }}),
total as (select count(*)::numeric as n from q)
select rule, description, orders, round(100 * orders / total.n, 2) as pct_of_orders
from (
    select 'R1 no_items' as rule, 'Excluded: order has no items' as description,
           count(*) filter (where exclusion_rule = 'R1 no_items') as orders from q
    union all
    select 'R2 no_payment', 'Excluded: order has no payment record',
           count(*) filter (where exclusion_rule = 'R2 no_payment') from q
    union all
    select 'R3 payment_mismatch', 'Excluded: payments differ from items + freight by > 1.00 BRL',
           count(*) filter (where exclusion_rule = 'R3 payment_mismatch') from q
    union all
    select 'Total excluded', 'Orders left out of the sales facts',
           count(*) filter (where exclusion_rule is not null) from q
    union all
    select 'D1 delivered_without_date', 'Kept in sales, left out of delivery metrics',
           count(*) filter (where exclusion_rule is null and delivered_without_date) from q
    union all
    select 'D2 timestamps_out_of_order', 'Kept in sales, left out of delivery metrics',
           count(*) filter (where exclusion_rule is null and timestamps_out_of_order) from q
) s, total
