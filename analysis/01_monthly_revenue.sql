-- Q1. Monthly revenue with a running total, month-on-month growth (LAG) and a
-- 3-month moving average. Complete months only (Jan 2017 to Aug 2018).
with monthly as (
    select d.month_start, sum(f.item_total) as revenue, count(distinct f.order_id) as orders
    from marts.fct_order_items f
    join marts.dim_date d on d.date_key = f.purchase_date_key
    where d.month_start between date '2017-01-01' and date '2018-08-01'
    group by 1
)
select
    to_char(month_start, 'YYYY-MM')                                        as month,
    orders,
    round(revenue / 1e3, 1)                                                as revenue_k_brl,
    round(sum(revenue) over w_run / 1e6, 2)                                as running_total_m_brl,
    round(100 * (revenue / lag(revenue) over w_order - 1), 1)              as mom_growth_pct,
    round(avg(revenue) over (w_order rows between 2 preceding and current row) / 1e3, 1)
                                                                           as moving_avg_3m_k_brl
from monthly
window w_order as (order by month_start),
       w_run   as (order by month_start rows between unbounded preceding and current row)
order by month_start;
