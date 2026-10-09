DC = docker compose
RUN = $(DC) run --rm

.PHONY: demo build incremental docs test clean

demo: clean              ## two nightly loads: Aug 1-20, then through Aug 31 (incremental + snapshot)
	$(DC) build
	$(RUN) generate --until 2026-08-20
	$(RUN) dbt build
	$(RUN) generate --until 2026-08-31
	$(RUN) dbt build
	$(RUN) dbt show --select fin_daily_city_revenue --limit 8

build:
	$(RUN) dbt build

incremental:
	$(RUN) generate --until 2026-08-31
	$(RUN) dbt build

docs:
	$(RUN) dbt docs generate
	$(DC) --profile tools up docs

test:
	$(RUN) pytest
	$(RUN) dbt test

clean:
	rm -rf data target logs
