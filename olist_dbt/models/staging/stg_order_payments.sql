-- Fixes: payment_type 'not_defined' -> 'unknown'; 0 instalments -> 1
-- (a payment is always at least one instalment).
select
    order_id,
    payment_sequential::int                                         as payment_sequential,
    case when payment_type = 'not_defined' then 'unknown'
         else payment_type end                                      as payment_type,
    greatest(payment_installments::int, 1)                          as payment_installments,
    payment_installments::int = 0                                   as installments_fixed,
    payment_type = 'not_defined'                                    as payment_type_fixed,
    payment_value::numeric(12, 2)                                   as payment_value
from {{ source('raw', 'order_payments') }}
