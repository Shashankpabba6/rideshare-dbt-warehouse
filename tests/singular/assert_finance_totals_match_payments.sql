-- the finance mart must add up to the payments ledger (within a rupee of rounding)
with mart as (select sum(net_fares_inr) as v from {{ ref('fin_daily_city_revenue') }}),
ledger as (select sum(amount_inr) as v from {{ ref('stg_payments') }})
select mart.v as mart_total, ledger.v as ledger_total
from mart, ledger
where abs(mart.v - ledger.v) > 1
