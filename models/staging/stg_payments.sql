select
    payment_id,
    trip_id,
    cast(paid_at as timestamp)              as paid_at,
    cast(amount_inr as decimal(12, 2))      as amount_inr,
    cast(tip_inr as decimal(12, 2))         as tip_inr,
    method,
    kind
from {{ source('raw', 'payments') }}
