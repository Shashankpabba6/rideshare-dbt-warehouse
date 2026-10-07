-- marketplace health: how much demand did we fill, how long did people wait, how often did we surge
with base as (
    select * from {{ ref('fct_trips') }}
)
select
    b.trip_date,
    c.city_name,
    count(*)                                                            as requests,
    round(avg(b.was_completed::int), 4)                                 as fulfilment_rate,
    round(avg((b.status = 'no_driver')::int), 4)                        as no_driver_rate,
    round(avg((b.status = 'rider_cancelled')::int), 4)                  as rider_cancel_rate,
    round(avg((b.status = 'driver_cancelled')::int), 4)                 as driver_cancel_rate,
    round(median(b.wait_to_accept_s), 0)                                as median_accept_s,
    round(quantile_cont(b.pickup_s, 0.9), 0)                            as p90_pickup_s,
    round(avg((b.surge_multiplier > 1)::int), 4)                        as surge_share,
    count(distinct b.driver_id) filter (where b.was_completed)          as active_drivers,
    round({{ safe_divide('count(*) filter (where b.was_completed)', 'count(distinct b.driver_id) filter (where b.was_completed)') }}, 2) as trips_per_driver
from base b
join {{ ref('dim_cities') }} c using (city_id)
group by 1, 2
