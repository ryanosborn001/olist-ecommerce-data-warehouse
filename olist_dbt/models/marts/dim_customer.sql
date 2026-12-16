select
    c.customer_id,
    c.customer_unique_id,
    c.zip_prefix,
    c.city,
    c.state,
    {{ brazil_region('c.state') }}  as region,
    g.latitude,
    g.longitude
from {{ ref('stg_customers') }} c
left join {{ ref('stg_geolocation') }} g using (zip_prefix)
