-- one row per trip with everything money-related rolled up
select
    trip_id,
    sum(amount_inr) filter (where kind = 'charge')            as charged_inr,
    coalesce(-sum(amount_inr) filter (where kind = 'refund'), 0) as refunded_inr,
    sum(amount_inr)                                            as net_paid_inr,
    sum(tip_inr)                                               as tips_inr,
    count(*)                                                   as payment_events
from {{ ref('stg_payments') }}
group by 1
