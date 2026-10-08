"""Raw source extracts for a ride-hailing app, written like a nightly export would land them.

data/raw/
    cities.csv                     static reference data
    riders.csv                     full extract, rewritten every run
    drivers.csv                    full extract (vehicle / rating tier / city change over time -> snapshot)
    trips/trips_YYYY-MM-DD.csv     one file per day, *including updates to earlier trips*
    payments/payments_YYYY-MM-DD.csv

Trips are re-exported when they change (e.g. completed trip later refunded), so the
same trip_id can appear in several daily files. The warehouse has to keep the latest.
"""
from __future__ import annotations

import argparse
from datetime import date, datetime, timedelta
from pathlib import Path

import numpy as np
import pandas as pd

START = date(2026, 8, 1)

CITIES = pd.DataFrame({
    "city_id": [1, 2, 3, 4],
    "city_name": ["Bengaluru", "Mumbai", "Hyderabad", "Pune"],
    "base_fare_inr": [50, 60, 45, 45],
    "per_km_inr": [14, 17, 13, 13],
    "per_min_inr": [1.5, 2.0, 1.25, 1.25],
    "commission_pct": [0.20, 0.22, 0.20, 0.18],
})
VEHICLES = {"auto": 0.6, "mini": 1.0, "sedan": 1.35, "suv": 1.8}


def simulate(until: date, seed: int = 21):
    rng = np.random.default_rng(seed)
    days = pd.date_range(START, until, freq="D").date

    n_riders, n_drivers = 40000, 700
    riders = pd.DataFrame({
        "rider_id": np.arange(1, n_riders + 1),
        "signup_date": [START - timedelta(days=int(x)) for x in rng.integers(0, 400, n_riders)],
        "home_city_id": rng.choice(CITIES.city_id, n_riders, p=[0.4, 0.3, 0.18, 0.12]),
        "referral_code_used": rng.random(n_riders) < 0.15,
    })
    drivers = pd.DataFrame({
        "driver_id": np.arange(1, n_drivers + 1),
        "city_id": rng.choice(CITIES.city_id, n_drivers, p=[0.4, 0.3, 0.18, 0.12]),
        "vehicle_type": rng.choice(list(VEHICLES), n_drivers, p=[0.3, 0.4, 0.2, 0.1]),
        "rating_tier": rng.choice(["standard", "gold", "platinum"], n_drivers, p=[0.7, 0.22, 0.08]),
        "onboarded_on": [START - timedelta(days=int(x)) for x in rng.integers(0, 700, n_drivers)],
        "is_active": True,
    })

    # trip frequency is heavy-tailed: a few commuters ride daily, most riders occasionally
    rider_w = rng.lognormal(0, 1.3, n_riders)
    rider_p = rider_w / rider_w.sum()

    trips, payments, open_trips = [], [], []
    tid, pid = 1, 1
    for d in days:
        # driver attribute changes (for the snapshot): upgrades, tier moves, relocations, churn
        for _ in range(int(rng.integers(2, 7))):
            i = int(rng.integers(n_drivers))
            what = rng.choice(["vehicle_type", "rating_tier", "city_id", "is_active"], p=[0.3, 0.4, 0.15, 0.15])
            if what == "vehicle_type":
                drivers.at[i, what] = rng.choice(list(VEHICLES))
            elif what == "rating_tier":
                drivers.at[i, what] = rng.choice(["standard", "gold", "platinum"])
            elif what == "city_id":
                drivers.at[i, what] = int(rng.choice(CITIES.city_id))
            else:
                drivers.at[i, what] = not drivers.at[i, what]

        weekend = d.weekday() >= 5
        n = int(rng.poisson(2600 * (1.15 if weekend else 1.0)))
        day_rows = []
        active = drivers[drivers.is_active]
        for _ in range(n):
            rider = riders.iloc[int(rng.choice(n_riders, p=rider_p))]
            city = int(rider.home_city_id) if rng.random() < 0.9 else int(rng.choice(CITIES.city_id))
            c = CITIES.set_index("city_id").loc[city]
            hour = int(rng.choice(24, p=_HOURS))
            requested = datetime(d.year, d.month, d.day, hour, int(rng.integers(60)), int(rng.integers(60)))
            peak = hour in (8, 9, 18, 19, 20)
            surge = round(float(rng.choice([1.0, 1.2, 1.5, 1.8], p=[0.55, 0.25, 0.15, 0.05] if peak else [0.9, 0.08, 0.02, 0.0])), 1)
            pool = active[active.city_id == city]
            x = rng.random()
            status = "completed" if x < 0.86 else "rider_cancelled" if x < 0.93 else "driver_cancelled" if x < 0.97 else "no_driver"
            driver = None if status == "no_driver" or pool.empty else pool.iloc[int(rng.integers(len(pool)))]
            if driver is None:
                status = "no_driver"
            km = round(float(rng.gamma(2.2, 3.2)), 2)
            mins = round(km * float(rng.uniform(2.4, 4.5)) + float(rng.normal(4, 1.5)), 1)
            mult = VEHICLES[driver.vehicle_type] if driver is not None else 1.0
            fare = 0.0
            accepted = started = completed = None
            if driver is not None:
                accepted = requested + timedelta(seconds=int(rng.integers(10, 240)))
            if status == "completed":
                started = accepted + timedelta(seconds=int(rng.integers(120, 900)))
                completed = started + timedelta(minutes=max(mins, 3))
                fare = round((c.base_fare_inr + c.per_km_inr * km + c.per_min_inr * mins) * mult * surge, 2)
            elif status == "rider_cancelled" and accepted is not None and rng.random() < 0.4:
                fare = 50.0  # cancellation fee
            row = {
                "trip_id": tid, "rider_id": int(rider.rider_id),
                "driver_id": None if driver is None else int(driver.driver_id),
                "city_id": city, "requested_at": requested, "accepted_at": accepted, "started_at": started,
                "completed_at": completed, "status": status, "distance_km": km if status == "completed" else None,
                "duration_min": mins if status == "completed" else None, "surge_multiplier": surge,
                "fare_inr": fare, "updated_at": completed or accepted or requested,
                "payment_method": rng.choice(["upi", "card", "cash", "wallet"], p=[0.5, 0.2, 0.2, 0.1]),
            }
            tid += 1
            day_rows.append(row)
            if fare > 0:
                tip = round(float(rng.choice([0, 0, 0, 10, 20, 50])), 2) if status == "completed" else 0.0
                payments.append({"payment_id": pid, "trip_id": row["trip_id"], "paid_at": row["updated_at"],
                                 "amount_inr": fare, "tip_inr": tip, "method": row["payment_method"],
                                 "kind": "charge", "_day": d})
                pid += 1
                if status == "completed":
                    open_trips.append(row)

        # a few completed trips from the last days get refunded -> the trip is re-exported
        refunded = set()
        for row in [r for r in open_trips if (d - r["completed_at"].date()).days in (1, 2)]:
            if rng.random() < 0.012:
                refunded.add(row["trip_id"])
                upd = {**row, "status": "refunded",
                       "updated_at": datetime(d.year, d.month, d.day, int(rng.integers(8, 22)), int(rng.integers(60)))}
                day_rows.append(upd)
                payments.append({"payment_id": pid, "trip_id": row["trip_id"], "paid_at": upd["updated_at"],
                                 "amount_inr": -row["fare_inr"], "tip_inr": 0.0, "method": row["payment_method"],
                                 "kind": "refund", "_day": d})
                pid += 1
        # a trip can only be refunded once
        open_trips = [r for r in open_trips if (d - r["completed_at"].date()).days < 3 and r["trip_id"] not in refunded]
        trips.append((d, pd.DataFrame(day_rows)))

    return riders, drivers, trips, pd.DataFrame(payments)


_H = np.array([1, 1, 1, 1, 1, 2, 4, 7, 10, 9, 6, 5, 6, 6, 5, 5, 6, 8, 10, 10, 8, 6, 4, 2], float)
_HOURS = _H / _H.sum()


def write(out: Path, until: date):
    riders, drivers, trips, payments = simulate(until)
    (out / "trips").mkdir(parents=True, exist_ok=True)
    (out / "payments").mkdir(parents=True, exist_ok=True)
    CITIES.to_csv(out / "cities.csv", index=False)
    riders.to_csv(out / "riders.csv", index=False)
    drivers.to_csv(out / "drivers.csv", index=False)
    for d, df in trips:
        df.to_csv(out / "trips" / f"trips_{d}.csv", index=False)
    for d, df in payments.groupby("_day"):
        df.drop(columns="_day").to_csv(out / "payments" / f"payments_{d}.csv", index=False)
    return len(trips), sum(len(t) for _, t in trips), len(payments)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--until", default="2026-08-31", help="last day to export (inclusive)")
    ap.add_argument("--out", default="data/raw")
    a = ap.parse_args()
    days, n_trips, n_pay = write(Path(a.out), date.fromisoformat(a.until))
    print(f"exported {days} days: {n_trips:,} trip rows, {n_pay:,} payment rows -> {a.out}")
