-- Fix: about 1 million rows for ~19,000 zip prefixes, with duplicates and some
-- points outside Brazil. Keep one centroid per zip prefix, using only points
-- inside Brazil's bounding box.
select
    lpad(geolocation_zip_code_prefix, 5, '0')                       as zip_prefix,
    percentile_cont(0.5) within group (order by geolocation_lat::float)  as latitude,
    percentile_cont(0.5) within group (order by geolocation_lng::float)  as longitude,
    count(*)                                                        as source_points
from {{ source('raw', 'geolocation') }}
where geolocation_lat::float  between -33.8 and 5.3
  and geolocation_lng::float  between -73.99 and -34.8
group by 1
