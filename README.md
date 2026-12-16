# Olist e-commerce data warehouse (PostgreSQL, dbt, Python, Power BI)

A tested data warehouse for the Olist Brazilian e-commerce dataset: nine linked
tables, about 100,000 orders from 2016 to 2018. Raw files are loaded by a Python
pipeline, cleaned and modelled into a star schema with dbt, secured with
row-level security, analysed with window-function SQL, and reported in Power BI.

![Power BI report, Overview page](docs/img/powerbi-overview.png)

**[Power BI report as PDF](docs/olist_sales_report.pdf)** (four pages) ·
**[dbt documentation and lineage graph](https://ryanosborn001.github.io/olist-ecommerce-data-warehouse/dbt/)** ·
**[Analysis results](docs/analysis_results.md)** ·
**Tools:** PostgreSQL, dbt, Python (pandas, SQLAlchemy, pytest), Power BI (DAX, row-level security)

**Built:** December 2026 · Personal project

## At a glance

| | |
|---|---|
| Source | 9 CSV files, 1.55 million rows (1 million of them geolocation) |
| Warehouse | 98,416 orders, 112,368 order items, R$15.8 million revenue (items + freight) |
| Data quality | 9 defect types fixed; 1,025 orders (1.03%) excluded under documented rules |
| Tests | 40 pytest checks on the raw load, 67 dbt tests, 13 pytest checks on row-level security |
| Security | 6 database roles; each regional manager sees only their region's sellers and sales |

## How it fits together

```mermaid
flowchart LR
    A[Kaggle CSVs<br/>data/raw] --> B[Python loader<br/>pandas + SQLAlchemy]
    B --> C[(raw schema<br/>text, as delivered)]
    B -. pytest .-> C
    C --> D[dbt staging<br/>types, fixes]
    D --> E[dbt intermediate<br/>quality flags, exclusion rules]
    E --> F[dbt marts<br/>star schema + RLS]
    F --> G[SQL analysis<br/>window functions]
    F --> H[Power BI report<br/>DAX + RLS]
```

## Star schema

```mermaid
erDiagram
    dim_date ||--o{ fct_order_items : "purchase_date_key"
    dim_customer ||--o{ fct_order_items : customer_id
    dim_seller ||--o{ fct_order_items : seller_id
    dim_product ||--o{ fct_order_items : product_id
    dim_date ||--o{ fct_orders : "purchase_date_key"
    dim_customer ||--o{ fct_orders : customer_id
    fct_order_items {
        text order_id PK
        int order_item_id PK
        numeric price
        numeric freight_value
        numeric item_total
        bool shipped_late_by_seller
    }
    fct_orders {
        text order_id PK
        int item_count
        numeric payment_value
        int review_score
        numeric delivery_days
        bool delivered_late
    }
    dim_seller { text seller_id PK  text state  text region }
    dim_customer { text customer_id PK  text customer_unique_id  text state  text region }
    dim_product { text product_id PK  text category }
    dim_date { int date_key PK  date date  int year  int month }
```

`fct_order_items` (one row per item) carries sales; `fct_orders` (one row per
order) carries delivery times and review scores.

## Data quality

The raw layer is an exact copy of the files (every column as text, row counts
reconciled by pytest). All fixes happen in dbt, so each one is visible in code.

**Defects fixed**

| # | Defect | Rows affected | Fix |
|---|---|---:|---|
| 1 | Seller city field holds state suffixes, separators and accents ("sao paulo - sp", "pinhais/pr"), plus an email address and a phone-style number | 33 sellers | Cleaned to the city name; non-city values set to NULL |
| 2 | Geolocation has many rows per zip prefix, including exact duplicates | 1,000,163 rows (261,831 duplicates) | One median centroid per zip prefix (19,010) |
| 3 | Geolocation points outside Brazil | 47 rows | Left out of the centroids |
| 4 | Products with no category | 610 products | Category set to `unknown` |
| 5 | Categories missing from the English translation table | 2 categories, 13 products | Added through the seed `category_translation_fixes` |
| 6 | Misspelled source columns (`product_name_lenght`, `product_description_lenght`) | 2 columns | Renamed in staging |
| 7 | Payment type `not_defined` | 3 payments | Set to `unknown` |
| 8 | Payments with 0 instalments | 2 payments | Set to 1 |
| 9 | Several reviews for one order, and review IDs reused across orders | 547 orders, 551 extra reviews | Keep the most recently answered review per order |

**Exclusion rules** (from [`int_order_quality`](olist_dbt/models/intermediate/int_order_quality.sql), counted in `marts.dq_summary`)

| Rule | Orders | % of orders | Effect |
|---|---:|---:|---|
| R1 order has no items (mostly unavailable or cancelled) | 775 | 0.78 | Excluded from the sales facts |
| R2 order has no payment record | 1 | 0.00 | Excluded from the sales facts |
| R3 payments differ from items + freight by more than R$1.00 | 249 | 0.25 | Excluded from the sales facts |
| **Total excluded** | **1,025** | **1.03** | |
| D1 status "delivered" but no delivery date | 8 | 0.01 | Kept in sales, left out of delivery metrics |
| D2 delivery timestamps out of order | 166 | 0.17 | Kept in sales, left out of delivery metrics |

## Tests

* **Raw load (pytest, 40 checks):** row counts match each file, load audit recorded,
  key fields not null and unique, timestamps and money fields well formed,
  review scores 1 to 5, every order item belongs to an order.
* **dbt (67 tests):** unique and not-null keys, relationships from every fact to
  every dimension, accepted values, positive prices, five-digit zip prefixes,
  valid Brazilian states, and four reconciliation tests (payments match items +
  freight for kept orders, fact revenue equals staging revenue, delivery times
  are non-negative, every order is either in the fact table or excluded by a rule).
* **Row-level security (pytest, 13 checks):** head office sees all rows; each
  manager sees only their region; the five regions add up to the whole; a role
  with no access row sees nothing.

## Row-level security

The rule is declared once, on `dim_seller`, and the facts inherit it:

* `dim_seller`: visible if the seller's region is listed for the current role in the seed `region_access` (head office has `ALL`).
* `fct_order_items`: visible if its seller is visible.
* `fct_orders`: visible if at least one of its items is visible.

dbt re-applies the policies after every build ([`macros/security.sql`](olist_dbt/macros/security.sql)).
The Power BI report uses the same six roles on `dim_seller` and `fct_orders` ([`powerbi/`](powerbi)).

| Role | Sellers | Orders | Revenue (R$) |
|---|---:|---:|---:|
| manager_southeast | 2,284 | 82,361 | 12,433,616 |
| manager_south | 668 | 13,293 | 2,630,644 |
| manager_northeast | 55 | 1,564 | 516,788 |
| manager_central_west | 79 | 1,468 | 226,111 |
| manager_north | 5 | 26 | 8,427 |
| head_office | 3,095 | 98,416 | 15,815,585 |

(Regional order counts add up to slightly more than the total because some orders
contain items from sellers in more than one region.)

## Findings

Full tables in [`docs/analysis_results.md`](docs/analysis_results.md); queries in [`analysis/`](analysis).

* **Late deliveries wreck reviews.** Late orders average 2.27 stars against 4.29 on time, and 62% of late orders get 1 or 2 stars (9% on time).
* **Delivery got much faster.** Average delivery time fell from 17.0 days (February 2018) to 7.7 days (August 2018); late rates peaked at 19% in March 2018.
* **The north waits longest.** Customers in Roraima wait 29 days on average, Amapá and Amazonas over 26 days, against 12.6 days overall.
* **Revenue is concentrated.** The top 1% of sellers earn 26% of revenue and the top 20% earn 82%; the bottom quarter earns under 1%.
* **Black Friday shows clearly.** November 2017 revenue rose 53% on October (LAG), the biggest monthly jump after the early ramp-up.
* **Few customers come back.** Only 3.1% of customers ordered more than once, with a median of 67 days between orders.

SQL used: window functions with explicit frames (`SUM ... OVER` running totals and moving averages, `LAG`, `RANK`, `DENSE_RANK`, `NTILE`, `ROW_NUMBER`), named windows, CTEs, `FILTER` aggregates, `percentile_cont`, row-level security policies.

## Why I built this

After the PL-300 Power BI certification I wanted a project that covered the whole
path from raw files to a report, not just the dashboard at the end. The Olist
data has the kind of messy, linked tables real businesses deal with, so it was a
good test of data modelling, data-quality rules and making sure each person only
sees the data they should.

## What I'd do next

Schedule the pipeline so it reruns on its own, load only new orders on each run
instead of rebuilding everything, and publish the report to the Power BI service
with the roles mapped to real users.

## Run it

Requires PostgreSQL 14+ running locally (on a Mac, [Postgres.app](https://postgresapp.com)) and Python 3.9+.

**Get the data.** Download the dataset from
[Kaggle: Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
and unzip the nine CSV files into `data/raw/`.

```bash
pip install -r requirements.txt
make db     # create the olist database (once)
make all    # load, test the load, dbt build, test security, run the analysis, build the docs
```

The whole run takes under a minute. Connection settings use the standard
`PGHOST`, `PGPORT`, `PGUSER`, `PGPASSWORD` and `PGDATABASE` variables, defaulting to
a local server, your user name and the `olist` database.

| Command | What it does |
|---|---|
| `make load` | Load the CSVs into the `raw` schema ([`pipeline/load_raw.py`](pipeline/load_raw.py)) |
| `make test-raw` | pytest checks on the raw load |
| `make build` | `dbt build`: seeds, models and tests, with row-level security |
| `make test-rls` | pytest checks on row-level security |
| `make analysis` | Run the window-function queries, write `docs/analysis_results.md` |
| `make docs` | dbt docs with lineage graph as one page, `docs/dbt/index.html` |
| `make export-bi` | Mart tables as CSV for Power BI |

## Repository layout

```
pipeline/     load_raw.py (raw load), export_for_powerbi.py
tests/        pytest: raw load checks, row-level security checks
olist_dbt/    dbt project
  models/staging/        8 views: typing and fixes
  models/intermediate/   int_order_quality: quality flags and exclusion rules
  models/marts/          dim_date, dim_customer, dim_seller, dim_product,
                         fct_order_items, fct_orders, dq_summary
  macros/                city cleaning, regions, row-level security, generic tests
  seeds/                 category_translation_fixes, region_access
  tests/                 reconciliation tests
analysis/     window-function queries and run_analysis.py
powerbi/      olist_sales.pbix, build guide, DAX measures, role definitions
docs/         analysis results, report PDF, screenshots, dbt documentation site
```

## Power BI report

[`powerbi/olist_sales.pbix`](powerbi/olist_sales.pbix) is a four-page report on
the warehouse marts, also available as a [PDF](docs/olist_sales_report.pdf). All
money is in Brazilian reais (R$). Every total matches the warehouse to the cent,
and the last page shows the check by region.

* **Overview:** revenue, orders, order value, delivery time, late deliveries and
  reviews, the monthly trend from January 2017 to August 2018, top categories,
  revenue by seller region and the six findings.
* **Delivery and customer experience:** delivery time and late deliveries by
  month, reviews for on-time against late orders, and the slowest customer states.
* **Sellers and regions:** revenue by seller region and state, late shipping by
  region and the top 10 sellers.
* **Data quality and method:** the defects fixed in dbt, the order exclusion
  rules and the reconciliation with the warehouse.

Each page has year and seller region slicers and a button to clear them.

![Overview](docs/img/powerbi-overview.png)
![Delivery and customer experience](docs/img/powerbi-delivery.png)
![Sellers and regions](docs/img/powerbi-sellers.png)
![Data quality and method](docs/img/powerbi-data-quality.png)

**Row-level security.** The report has the same six roles as the database. Viewed
as Manager South, the Overview shows only the 13,293 orders and R$2.63 million
sold by sellers in the South:

![Overview viewed as Manager South](docs/img/powerbi-rls-south.png)

**Open it.** Open `olist_sales.pbix` in Power BI Desktop (Windows, free). The
data is already in the file, so it opens without a database. To refresh from your
own export, run `make export-bi`, then in Power BI Desktop choose
**Transform data > Edit parameters** and set `DataFolder` to the folder that holds
the CSV files. To test the roles, use **Modeling > View as**. The measures are
listed in [`powerbi/measures.dax`](powerbi/measures.dax) and the build steps in
[`powerbi/README.md`](powerbi/README.md).

## Data and licence

Data: Olist, *Brazilian E-Commerce Public Dataset by Olist*, Kaggle, CC BY-NC-SA 4.0. The raw CSV files are not included in this repository; the `.pbix` file contains the modelled tables. Code: MIT.
