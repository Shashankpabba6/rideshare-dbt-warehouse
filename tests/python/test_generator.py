from datetime import date

from generator.generate import simulate


def test_generator_invariants():
    riders, drivers, trips, payments = simulate(date(2026, 8, 4), seed=3)
    all_trips = __import__("pandas").concat([t for _, t in trips])
    # every refund refers to a trip that was charged, and only once
    refunds = payments[payments.kind == "refund"]
    assert refunds.trip_id.is_unique
    assert set(refunds.trip_id) <= set(payments[payments.kind == "charge"].trip_id)
    # completed trips always have a driver and a positive fare
    done = all_trips[all_trips.status == "completed"]
    assert done.driver_id.notna().all() and (done.fare_inr > 0).all()
    # re-exported trips (refunds) keep their original id
    assert all_trips.trip_id.duplicated().sum() == len(refunds)
