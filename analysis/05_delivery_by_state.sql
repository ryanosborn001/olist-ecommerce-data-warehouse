-- Q5. Which customer states wait longest? DENSE_RANK on average delivery time,
-- with the late rate and average review score (late orders score lower).
select c.state,
       count(*)                                                          as delivered_orders,
       round(avg(f.delivery_days), 1)                                    as avg_delivery_days,
       dense_rank() over (order by round(avg(f.delivery_days), 1) desc)  as slowest_rank,
       round(100 * avg(f.delivered_late::int), 1)                        as late_pct,
       round(avg(f.review_score), 2)                                     as avg_review
from marts.fct_orders f
join marts.dim_customer c using (customer_id)
where f.in_delivery_metrics
group by c.state
order by slowest_rank
limit 10;
