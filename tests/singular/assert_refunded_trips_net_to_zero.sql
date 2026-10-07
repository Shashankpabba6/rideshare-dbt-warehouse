select trip_id, net_fare_inr
from {{ ref('fct_trips') }}
where status = 'refunded' and net_fare_inr <> 0
