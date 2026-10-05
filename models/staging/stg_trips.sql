-- the export re-sends a trip every time it changes; keep the newest version
with source as (
    select *, regexp_extract(filename, 'trips_(\d{4}-\d{2}-\d{2})', 1) as export_date
    from {{ source('raw', 'trips') }}
),

latest as (
    select *
    from source
    qualify row_number() over (partition by trip_id order by updated_at desc, export_date desc) = 1
)

select
    trip_id,
    rider_id,
    cast(driver_id as bigint)                     as driver_id,   -- empty for no_driver trips, so csv sniffing guesses double
    city_id,
    cast(requested_at as timestamp)               as requested_at,
    cast(accepted_at as timestamp)                as accepted_at,
    cast(started_at as timestamp)                 as started_at,
    cast(completed_at as timestamp)               as completed_at,
    cast(updated_at as timestamp)                 as updated_at,
    cast(requested_at as date)                    as trip_date,
    status,
    status in ('completed', 'refunded')           as was_completed,
    distance_km,
    duration_min,
    surge_multiplier,
    cast(fare_inr as decimal(12, 2))              as fare_inr,
    payment_method,
    cast(export_date as date)                     as export_date
from latest
