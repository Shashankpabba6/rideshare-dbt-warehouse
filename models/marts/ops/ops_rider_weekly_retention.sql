-- of the riders whose first completed trip was in week W, what share rode again in week W+n
with firsts as (
    select rider_id, first_trip_week from {{ ref('dim_riders') }} where first_trip_week is not null
),
activity as (
    select distinct rider_id, date_trunc('week', trip_date) as week
    from {{ ref('fct_trips') }}
    where was_completed
),
joined as (
    select f.first_trip_week, f.rider_id, date_diff('week', f.first_trip_week, a.week) as weeks_since_first
    from firsts f join activity a using (rider_id)
),
cohort_size as (
    select first_trip_week, count(*) as riders from firsts group by 1
)
select
    j.first_trip_week,
    s.riders                                          as cohort_riders,
    j.weeks_since_first,
    count(distinct j.rider_id)                        as active_riders,
    round(count(distinct j.rider_id) / s.riders, 4)   as retention
from joined j
join cohort_size s using (first_trip_week)
group by 1, 2, 3
