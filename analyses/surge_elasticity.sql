-- ad-hoc: do riders cancel more when surge is higher?
select
    surge_multiplier,
    count(*) as requests,
    round(avg((status = 'rider_cancelled')::int), 4) as rider_cancel_rate,
    round(avg(was_completed::int), 4) as completion_rate
from {{ ref('fct_trips') }}
group by 1
order by 1
