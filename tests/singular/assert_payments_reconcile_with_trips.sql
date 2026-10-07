-- every completed trip must have been charged exactly its fare (before refunds)
select t.trip_id, t.gross_fare_inr, p.charged_inr
from {{ ref('fct_trips') }} t
left join {{ ref('int_trip_payments') }} p using (trip_id)
where t.was_completed
  and coalesce(p.charged_inr, 0) <> t.gross_fare_inr
