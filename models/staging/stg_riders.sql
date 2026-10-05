select
    rider_id,
    cast(signup_date as date)        as signup_date,
    home_city_id,
    referral_code_used
from {{ source('raw', 'riders') }}
