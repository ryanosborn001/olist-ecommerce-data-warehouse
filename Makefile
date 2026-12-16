# Olist e-commerce data warehouse. Requires PostgreSQL running locally (see README).
PY  ?= python3
DBT ?= dbt
DBT_ARGS = --project-dir olist_dbt --profiles-dir olist_dbt

.PHONY: all db load test-raw build test-rls analysis docs export-bi clean

all: load test-raw build test-rls analysis docs   ## everything, in order

db:                 ## create the olist database (once)
	createdb olist || true

load:               ## load the nine CSV files into the raw schema
	$(PY) pipeline/load_raw.py

test-raw:           ## pytest checks on the raw load
	$(PY) -m pytest tests/test_raw_load.py -q

build:              ## dbt seeds, models and tests (staging -> marts), with row-level security
	$(DBT) build $(DBT_ARGS)

test-rls:           ## pytest checks that each role sees only its own region
	$(PY) -m pytest tests/test_row_level_security.py -q

analysis:           ## run the window-function queries, write docs/analysis_results.md
	$(PY) analysis/run_analysis.py

docs:               ## dbt documentation with lineage graph, as one static page
	$(DBT) docs generate --static $(DBT_ARGS)
	mkdir -p docs/dbt && cp olist_dbt/target/static_index.html docs/dbt/index.html

export-bi:          ## mart tables as CSV for Power BI (powerbi/data/)
	$(PY) pipeline/export_for_powerbi.py

clean:
	rm -rf olist_dbt/target olist_dbt/logs logs
