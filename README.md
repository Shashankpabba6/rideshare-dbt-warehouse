# Rideshare dbt Warehouse

An analytics-engineering project: a **dbt + DuckDB** warehouse for a ride-hailing app (simulated
Indian cities), built the way a real dbt repo should look. It has layered models, an incremental fact table
that handles late changes, an SCD2 snapshot, reusable macros, custom generic tests, reconciliation
tests, exposures and docs.

```mermaid
flowchart LR
    subgraph raw[data/raw - nightly CSV extracts]
        r1[trips/*.csv]:::s
        r2[payments/*.csv]:::s
        r3[drivers.csv]:::s
        r4[riders.csv]:::s
        r5[cities.csv]:::s
    end
    raw --> stg[staging<br/>views, typed + deduped]
    stg --> snap[(snap_drivers<br/>SCD2 snapshot)]
    stg --> int[intermediate<br/>int_trip_payments]
    snap --> core
    int --> core[core<br/>fct_trips incremental<br/>dim_drivers / dim_riders / dim_cities]
    core --> fin[finance<br/>daily city revenue<br/>weekly driver payouts]
    core --> ops[ops<br/>marketplace health<br/>rider retention]
    fin & ops --> exp([exposure: city ops dashboard])
    classDef s fill:#eef,stroke:#99c
```

## What makes it non-trivial

| problem in the source data | how the warehouse handles it |
|---|---|
| A trip is **re-exported** when it changes (e.g. refunded two days later) | `stg_trips` keeps the newest version with `qualify row_number()` |
| Late changes to recent trips | `fct_trips` is **incremental** (`delete+insert` on `trip_id`) and reprocesses a trailing `incremental_lookback_days` window. Verified: incremental output is identical to a full refresh |
| Drivers change city, vehicle and tier over time | `snap_drivers` (check strategy) feeds `dim_drivers` (SCD2). `fct_trips` joins on `requested_at between valid_from and valid_to`, so a trip keeps the vehicle type the driver had *at the time* |
| Money has to reconcile | `int_trip_payments` rolls charges, refunds and tips up per trip. Singular tests check that every completed trip was charged exactly its fare, that refunded trips net to zero, and that the finance mart totals match the payments ledger |
| CSV type sniffing guesses `driver_id` as a double (it's empty for `no_driver` trips) | explicit cast in staging |

The tests earned their keep: the first build failed `assert_refunded_trips_net_to_zero` and
`non_negative(net_fare_inr)` because the generator could refund the same trip twice. That was fixed at the source.

## Models

| layer | model | grain |
|---|---|---|
| staging | `stg_trips`, `stg_payments`, `stg_drivers`, `stg_riders`, `stg_cities` | 1:1 with source (deduped) |
| snapshot | `snap_drivers` | driver × version |
| intermediate | `int_trip_payments` (ephemeral) | trip |
| core | `fct_trips` (incremental) | trip request |
| core | `dim_drivers` (SCD2), `dim_riders`, `dim_cities` | |
| finance | `fin_daily_city_revenue` | day × city: gross bookings, refunds, take rate, driver earnings, tips |
| finance | `fin_driver_weekly_payouts` | week × driver |
| ops | `ops_city_daily_marketplace` | day × city: fulfilment, no-driver / cancel rates, median accept time, p90 pickup, surge share, trips per driver |
| ops | `ops_rider_weekly_retention` | first-trip week × weeks since (only fully observed weeks) |

**Tests (35):** `unique`, `not_null`, `relationships` and `accepted_values` on the keys and enums, plus:
- custom generic tests: `non_negative`, `ordered_timestamps` (requested ≤ accepted ≤ started ≤ completed), and
  `dbt_utils_like_unique_combination` (grain checks without pulling in a package)
- singular reconciliation tests in `tests/singular/`
- source freshness on `trips.updated_at`

**Macros:** `generate_schema_name` (clean `core` / `finance` / `ops` schemas), `safe_divide`, `seconds_between`.

## Running it

```bash
make demo   # docker: generate Aug 1-20 -> dbt build -> generate through Aug 31 -> dbt build (incremental + snapshot)
make docs   # dbt docs (lineage graph) on http://localhost:8080
make test   # python generator tests + dbt tests
```

Without Docker:

```bash
python -m venv .venv && source .venv/bin/activate && pip install -r requirements.txt
export DBT_PROFILES_DIR=.
python -m generator.generate --until 2026-08-20 && dbt build
python -m generator.generate --until 2026-08-31 && dbt build      # second "night"
dbt show --select fin_daily_city_revenue
```

## Sample output

`fin_daily_city_revenue` (2026-08-31):

| city | completed trips | net fares (₹) | platform revenue (₹) | take rate | avg fare (₹) |
|---|---:|---:|---:|---:|---:|
| Bengaluru | 902 | 1,90,860 | 38,172 | 20% | 211.60 |
| Mumbai | 658 | 1,74,415 | 38,371 | 22% | 265.07 |
| Hyderabad | 450 | 85,955 | 17,191 | 20% | 191.01 |
| Pune | 281 | 54,971 | 9,895 | 18% | 195.63 |

Mumbai does fewer trips than Bengaluru but nearly the same platform revenue, thanks to higher fares and a 22%
commission. Across August every city fulfils ~86% of requests, with ~3% lost to "no driver available".

## Layout

```
generator/          source extract simulator
models/staging/     sources + staging views + their tests
models/intermediate/
models/marts/{core,finance,ops}/
snapshots/          snap_drivers
macros/             schema naming + helpers
tests/generic/      custom generic tests
tests/singular/     reconciliation tests
tests/python/       generator invariants (pytest)
analyses/           ad-hoc: surge vs cancellation
```
