-- Q7. Repeat purchasing: share of customers who bought more than once, and the
-- typical gap between consecutive orders (LAG over each customer's orders).
with orders as (
    select c.customer_unique_id, f.purchased_at,
           lag(f.purchased_at) over (partition by c.customer_unique_id order by f.purchased_at) as prev_purchase
    from marts.fct_orders f
    join marts.dim_customer c using (customer_id)
),
per_customer as (
    select customer_unique_id, count(*) as orders from orders group by 1
)
select
    (select count(*) from per_customer)                                              as customers,
    (select round(100 * avg((orders > 1)::int), 2) from per_customer)                as pct_repeat_customers,
    (select round((percentile_cont(0.5) within group (
         order by extract(epoch from purchased_at - prev_purchase) / 86400))::numeric, 0)
     from orders where prev_purchase is not null
       and purchased_at - prev_purchase > interval '1 hour')                         as median_days_between_orders;
