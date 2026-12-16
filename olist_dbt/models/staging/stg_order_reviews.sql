-- Fix: some orders have several reviews and some review_ids are reused across
-- orders. Keep one review per order: the most recently answered.
with ranked as (
    select
        review_id,
        order_id,
        review_score::int                       as review_score,
        review_comment_title                    as comment_title,
        review_comment_message                  as comment_message,
        review_creation_date::timestamp         as created_at,
        review_answer_timestamp::timestamp      as answered_at,
        row_number() over (
            partition by order_id
            order by review_answer_timestamp::timestamp desc, review_id
        )                                       as review_rank,
        count(*) over (partition by order_id)   as reviews_for_order
    from {{ source('raw', 'order_reviews') }}
)
select review_id, order_id, review_score, comment_title, comment_message,
       created_at, answered_at, reviews_for_order
from ranked
where review_rank = 1
