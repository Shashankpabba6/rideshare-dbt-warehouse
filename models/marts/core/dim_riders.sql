with trips as (
    select
        rider_id,
        min(trip_date) filter (where was_completed)  as first_trip_date,
        max(trip_date) filter (where was_completed)  as last_trip_date,
        count(*) filter (where was_completed)        as completed_trips,
        count(*)                                     as requested_trips
    from {{ ref('stg_trips') }}
    group by 1
)
select
    r.rider_id,
    r.signup_date,
    r.home_city_id,
    r.referral_code_used,
    t.first_trip_date,
    t.last_trip_date,
    coalesce(t.completed_trips, 0)                   as completed_trips,
    coalesce(t.requested_trips, 0)                   as requested_trips,
    date_trunc('week', t.first_trip_date)            as first_trip_week
from {{ ref('stg_riders') }} r
left join trips t using (rider_id)
