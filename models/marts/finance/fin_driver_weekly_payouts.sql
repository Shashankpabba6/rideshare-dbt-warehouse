select
    date_trunc('week', t.trip_date)              as week_start,
    t.driver_id,
    any_value(t.vehicle_type)                    as vehicle_type,
    count(*) filter (where t.was_completed)      as completed_trips,
    round(sum(t.distance_km), 1)                 as km_driven,
    round(sum(t.driver_earnings_inr), 2)         as payout_inr,
    round(sum(t.tips_inr), 2)                    as tips_inr
from {{ ref('fct_trips') }} t
where t.driver_id is not null
group by 1, 2
