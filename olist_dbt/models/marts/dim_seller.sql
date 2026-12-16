{{ config(post_hook="{{ rls_dim_seller() }}") }}

select
    s.seller_id,
    s.zip_prefix,
    s.city,
    s.state,
    {{ brazil_region('s.state') }}  as region,
    g.latitude,
    g.longitude
from {{ ref('stg_sellers') }} s
left join {{ ref('stg_geolocation') }} g using (zip_prefix)
