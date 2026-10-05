select
    city_id,
    city_name,
    base_fare_inr,
    per_km_inr,
    per_min_inr,
    commission_pct
from {{ source('raw', 'cities') }}
