-- Q4. Delivery performance by month: average delivery time, change on the
-- previous month (LAG), and the late-delivery rate (delivered after the
-- promised date). Orders under delivery rules D1 and D2 are excluded.
with monthly as (
    select date_trunc('month', purchased_at)::date               as month_start,
           count(*)                                              as delivered_orders,
           avg(delivery_days)                                    as avg_days,
           avg(promised_days)                                    as avg_promised_days,
           avg(delivered_late::int)                              as late_rate
    from marts.fct_orders
    where in_delivery_metrics
      and purchased_at >= date '2017-01-01' and purchased_at < date '2018-09-01'
    group by 1
)
select to_char(month_start, 'YYYY-MM')                                   as month,
       delivered_orders,
       round(avg_days, 1)                                                as avg_delivery_days,
       round(avg_days - lag(avg_days) over (order by month_start), 1)    as change_vs_prev_month,
       round(avg_promised_days, 1)                                       as avg_promised_days,
       round(100 * late_rate, 1)                                         as late_pct
from monthly
order by month_start;
