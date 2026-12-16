-- Q2. Top 3 sellers by revenue within each of the five biggest seller states
-- (RANK), with each seller's share of its state's revenue.
with seller_rev as (
    select s.state, f.seller_id, sum(f.item_total) as revenue, count(distinct f.order_id) as orders
    from marts.fct_order_items f
    join marts.dim_seller s using (seller_id)
    group by 1, 2
),
ranked as (
    select *,
           rank() over (partition by state order by revenue desc)           as state_rank,
           revenue / sum(revenue) over (partition by state)                 as share_of_state,
           sum(revenue) over (partition by state)                           as state_revenue
    from seller_rev
),
top_states as (
    select state from seller_rev group by state order by sum(revenue) desc limit 5
)
select state, state_rank, left(seller_id, 8) || '...' as seller, orders,
       round(revenue / 1e3, 1) as revenue_k_brl,
       round(100 * share_of_state, 1) as pct_of_state_revenue
from ranked
where state_rank <= 3 and state in (select state from top_states)
order by state_revenue desc, state_rank;
