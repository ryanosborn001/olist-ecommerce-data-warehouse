-- Revenue by seller region (for the Power BI row-level security check)
select s.region,
       count(distinct s.seller_id)              as sellers,
       count(distinct f.order_id)               as orders,
       round(sum(f.item_total), 2)              as revenue_brl
from marts.fct_order_items f
join marts.dim_seller s using (seller_id)
group by 1
order by revenue_brl desc;
