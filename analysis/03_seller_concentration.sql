-- Q3. How concentrated is revenue? Cumulative share of revenue by seller
-- (running total over sellers ranked by revenue) and seller quartiles (NTILE).
with seller_rev as (
    select seller_id, sum(item_total) as revenue
    from marts.fct_order_items group by 1
),
ranked as (
    select seller_id, revenue,
           row_number() over (order by revenue desc)                                  as rn,
           count(*) over ()                                                           as sellers,
           sum(revenue) over (order by revenue desc rows between unbounded preceding and current row)
               / sum(revenue) over ()                                                 as cum_share,
           ntile(4) over (order by revenue desc)                                      as quartile
    from seller_rev
)
select 'Top 1% of sellers'  as seller_group, round(100 * max(cum_share) filter (where rn <= ceil(sellers * 0.01)), 1) as pct_of_revenue from ranked
union all
select 'Top 10% of sellers', round(100 * max(cum_share) filter (where rn <= ceil(sellers * 0.10)), 1) from ranked
union all
select 'Top 20% of sellers', round(100 * max(cum_share) filter (where rn <= ceil(sellers * 0.20)), 1) from ranked
union all
select 'Bottom quartile (Q4)', round(100 * sum(revenue) filter (where quartile = 4) / sum(revenue), 1) from ranked;
