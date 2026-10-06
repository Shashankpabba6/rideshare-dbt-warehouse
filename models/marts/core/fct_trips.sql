{{
    config(
        materialized='incremental',
        unique_key='trip_id',
        incremental_strategy='delete+insert',
        on_schema_change='append_new_columns',
    )
}}
-- grain: one row per trip. Incremental on trip_date with a lookback window, because a trip
-- can still change (refund) a couple of days after it happened.

with trips as (
    select * from {{ ref('stg_trips') }}
    {% if is_incremental() %}
    where trip_date >= (select max(trip_date) from {{ this }}) - interval {{ var('incremental_lookback_days') }} day
    {% endif %}
),

money as (select * from {{ ref('int_trip_payments') }}),
cities as (select * from {{ ref('stg_cities') }}),
drivers as (select * from {{ ref('dim_drivers') }})

select
    t.trip_id,
    t.trip_date,
    t.requested_at,
    t.rider_id,
    t.driver_id,
    d.driver_sk,                      -- driver attributes as they were when the trip was requested
    d.vehicle_type,
    d.rating_tier,
    t.city_id,
    t.status,
    t.was_completed,
    t.surge_multiplier,
    t.distance_km,
    t.duration_min,
    {{ seconds_between('t.requested_at', 't.accepted_at') }}   as wait_to_accept_s,
    {{ seconds_between('t.accepted_at', 't.started_at') }}     as pickup_s,
    t.fare_inr                                                  as gross_fare_inr,
    coalesce(m.refunded_inr, 0)                                 as refunded_inr,
    coalesce(m.net_paid_inr, 0)                                 as net_fare_inr,
    coalesce(m.tips_inr, 0)                                     as tips_inr,
    round(coalesce(m.net_paid_inr, 0) * c.commission_pct, 2)    as platform_revenue_inr,
    round(coalesce(m.net_paid_inr, 0) * (1 - c.commission_pct) + coalesce(m.tips_inr, 0), 2) as driver_earnings_inr,
    t.payment_method,
    t.updated_at
from trips t
left join money m using (trip_id)
left join cities c using (city_id)
left join drivers d
       on d.driver_id = t.driver_id
      and t.requested_at >= d.valid_from
      and t.requested_at <  d.valid_to
