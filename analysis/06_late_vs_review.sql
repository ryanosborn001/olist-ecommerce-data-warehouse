-- Q6. Do late deliveries hurt reviews?
select case when delivered_late then 'Late' else 'On time' end    as delivery,
       count(*)                                                   as orders,
       round(avg(review_score), 2)                                as avg_review,
       round(100 * avg((review_score <= 2)::int), 1)              as pct_1_or_2_stars
from marts.fct_orders
where in_delivery_metrics and review_score is not null
group by 1
order by 1;
