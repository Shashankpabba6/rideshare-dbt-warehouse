-- SCD2 driver dimension built on the snapshot. Join facts on driver_id + time range.
select
    md5(cast(driver_id as varchar) || '|' || cast(dbt_valid_from as varchar)) as driver_sk,
    driver_id,
    city_id,
    vehicle_type,
    rating_tier,
    is_active,
    onboarded_on,
    dbt_valid_from                                   as valid_from,
    coalesce(dbt_valid_to, timestamp '9999-12-31')   as valid_to,
    dbt_valid_to is null                             as is_current
from {{ ref('snap_drivers') }}
