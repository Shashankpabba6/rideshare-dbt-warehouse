-- daily P&L view per city. "gross bookings" = fares at trip time; refunds land on the
-- trip's date (not the refund date) so a day's numbers can still move for ~3 days.
select
    t.trip_date,
    c.city_name,
    count(*) filter (where t.was_completed)                         as completed_trips,
    round(sum(t.gross_fare_inr), 2)                                 as gross_bookings_inr,
    round(sum(t.refunded_inr), 2)                                   as refunds_inr,
    round(sum(t.net_fare_inr), 2)                                   as net_fares_inr,
    round(sum(t.platform_revenue_inr), 2)                           as platform_revenue_inr,
    round(sum(t.driver_earnings_inr), 2)                            as driver_earnings_inr,
    round(sum(t.tips_inr), 2)                                       as tips_inr,
    round({{ safe_divide('sum(t.platform_revenue_inr)', 'sum(t.net_fare_inr)') }}, 4) as take_rate,
    round({{ safe_divide('sum(t.net_fare_inr)', 'count(*) filter (where t.was_completed)') }}, 2) as avg_fare_inr
from {{ ref('fct_trips') }} t
join {{ ref('dim_cities') }} c using (city_id)
group by 1, 2
