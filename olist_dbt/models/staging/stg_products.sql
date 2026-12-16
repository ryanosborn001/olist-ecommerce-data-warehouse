-- Fix: misspelled source columns (product_name_lenght, ...) are renamed.
-- Fix: missing categories become 'unknown'; categories without an English
-- name in the source translation table are filled from the seed
-- category_translation_fixes.
with translation as (
    select product_category_name, product_category_name_english
    from {{ source('raw', 'category_translation') }}
    union all
    select product_category_name, product_category_name_english
    from {{ ref('category_translation_fixes') }}
)
select
    p.product_id,
    coalesce(p.product_category_name, 'unknown')                    as category_name_pt,
    coalesce(t.product_category_name_english,
             case when p.product_category_name is null then 'unknown' end,
             p.product_category_name)                               as category,
    p.product_category_name is null                                 as category_missing,
    p.product_category_name is not null
        and t.product_category_name_english is null                 as translation_missing,
    p.product_name_lenght::int                                      as name_length,
    p.product_description_lenght::int                               as description_length,
    p.product_photos_qty::int                                       as photos_qty,
    p.product_weight_g::numeric                                     as weight_g,
    p.product_length_cm::numeric                                    as length_cm,
    p.product_height_cm::numeric                                    as height_cm,
    p.product_width_cm::numeric                                     as width_cm
from {{ source('raw', 'products') }} p
left join translation t using (product_category_name)
