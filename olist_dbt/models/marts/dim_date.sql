with bounds as (
    select min(purchased_at)::date as first_day,
           greatest(max(purchased_at), max(estimated_delivery_at), max(delivered_to_customer_at))::date as last_day
    from {{ ref('stg_orders') }}
)
select
    to_char(d, 'YYYYMMDD')::int             as date_key,
    d::date                                 as date,
    extract(year from d)::int               as year,
    extract(quarter from d)::int            as quarter,
    extract(month from d)::int              as month,
    to_char(d, 'Mon')                       as month_name,
    date_trunc('month', d)::date            as month_start,
    extract(isodow from d)::int             as day_of_week,
    to_char(d, 'Dy')                        as day_name,
    extract(isodow from d) in (6, 7)        as is_weekend
from bounds, generate_series(first_day, last_day, interval '1 day') as d
