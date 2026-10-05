select
    driver_id,
    city_id,
    lower(vehicle_type)              as vehicle_type,
    lower(rating_tier)               as rating_tier,
    cast(onboarded_on as date)       as onboarded_on,
    is_active
from {{ source('raw', 'drivers') }}
