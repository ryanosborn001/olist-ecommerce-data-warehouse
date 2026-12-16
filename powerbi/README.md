# Power BI report: build guide

Power BI Desktop runs on Windows only. The finished report is
[`olist_sales.pbix`](olist_sales.pbix) in this folder, with a PDF copy at
[`docs/olist_sales_report.pdf`](../docs/olist_sales_report.pdf). This guide sets
out how it is built on the warehouse's `marts` schema, so it can be rebuilt or
checked.

The `.pbix` reads the CSV files through a parameter, `DataFolder`. To refresh it
from your own export, choose **Transform data > Edit parameters**, set
`DataFolder` to the folder that holds the six CSV files, then **Refresh**.

## 1. Get the data into Power BI

You have two options. Option A is simpler if the Windows machine is not the Mac
running PostgreSQL.

**Option A: CSV export (works anywhere).** On the Mac, from the repository folder:

```bash
make export-bi
```

This writes the six mart tables to `powerbi/data/*.csv`. Copy that folder to the
Windows machine and, in Power BI, use **Get data > Text/CSV** for each file.

**Option B: live PostgreSQL connection.** In Power BI, **Get data > PostgreSQL
database**, server `<mac-ip>:5432`, database `olist`, Import mode. Select the
tables in the `marts` schema. (PostgreSQL must be set to accept network
connections for this.)

Load these tables: `dim_date`, `dim_customer`, `dim_seller`, `dim_product`,
`fct_order_items`, `fct_orders`.

## 2. Model view: relationships

Power BI may auto-detect some of these. Make sure exactly these exist, all
**many-to-one, single direction** (dimension filters fact):

| From (many) | To (one) |
|---|---|
| `fct_order_items[seller_id]` | `dim_seller[seller_id]` |
| `fct_order_items[product_id]` | `dim_product[product_id]` |
| `fct_order_items[customer_id]` | `dim_customer[customer_id]` |
| `fct_order_items[purchase_date_key]` | `dim_date[date_key]` |
| `fct_orders[customer_id]` | `dim_customer[customer_id]` |
| `fct_orders[purchase_date_key]` | `dim_date[date_key]` |

Then:
* Mark `dim_date` as a date table (**Table tools > Mark as date table**, column `date`).
* Sort `dim_date[month_name]` by `dim_date[month]`.
* Hide the key columns on the fact tables.

## 3. Measures

Create a blank table called `_Measures` (**Home > Enter data**, then delete its
column) and add the measures from [`measures.dax`](measures.dax), one at a time
(**New measure**, paste one block).

## 4. Row-level security

**Modeling > Manage roles > New**. Create these roles, each with a filter on
`dim_seller` and one on `fct_orders` (see [`rls_roles.md`](rls_roles.md) for the
full filters):

| Role | `dim_seller` filter | `fct_orders` filter |
|---|---|---|
| Head office | *(no filter)* | *(no filter)* |
| Manager Southeast | `[region] = "Southeast"` | `CONTAINSSTRING ( [seller_regions], "\|Southeast\|" )` |
| Manager South | `[region] = "South"` | `CONTAINSSTRING ( [seller_regions], "\|South\|" )` |
| Manager Northeast | `[region] = "Northeast"` | `CONTAINSSTRING ( [seller_regions], "\|Northeast\|" )` |
| Manager Central-West | `[region] = "Central-West"` | `CONTAINSSTRING ( [seller_regions], "\|Central-West\|" )` |
| Manager North | `[region] = "North"` | `CONTAINSSTRING ( [seller_regions], "\|North\|" )` |

The `dim_seller` filter flows into `fct_order_items`, so each manager sees only
their region's sellers and sales. `fct_orders` is linked to customers, not
sellers, so it gets its own filter: `seller_regions` is a hidden column, built in
Power Query, that lists the regions of the sellers on each order (for example
`|South|Southeast|`). An order is visible when at least one of its items is.
These are the same rules as the PostgreSQL policies in the warehouse, which are
tested by `tests/test_row_level_security.py`.

**Test it:** **Modeling > View as**, pick *Manager South*. Revenue should fall
to R$2,630,644.05 and orders to 13,293, the figures in the table below.

Expected item revenue (price + freight) by seller region, from the warehouse:
see `docs/analysis_results.md`, section "Revenue by seller region (for the
Power BI row-level security check)".

## 5. Report pages

**Page 1: Overview**
* Cards: `Revenue`, `Orders`, `Average order value`, `Late delivery %`, `Average review`.
* Line chart: `dim_date[month_start]` on the axis, `Revenue` and `Revenue 3M moving avg`.
* Bar chart: `dim_product[category]` by `Revenue`, top 10 (filter pane, Top N).
* Slicers: `dim_date[year]`, `dim_seller[region]`.

**Page 2: Delivery**
* Line chart: `dim_date[month_start]` by `Average delivery days` and `Late delivery %`.
* Filled map or table: `dim_customer[state]` by `Average delivery days`.
* Clustered bar: `Average review` for late vs on-time (use `fct_orders[delivered_late]` on the axis).

**Page 3: Sellers**
* Table: `dim_seller[seller_id]`, `dim_seller[state]`, `Revenue`, `Seller rank`, `Orders`.
* Map: `dim_seller[latitude]`, `dim_seller[longitude]`, size by `Revenue`.

Note: the delivery and review measures on `fct_orders` follow the seller region
slicer through `TREATAS` on the order ids in `fct_order_items`, and the roles
through the `fct_orders` filter above. Seller-side delivery (shipping on time) is
on `fct_order_items[shipped_late_by_seller]`; use the `Seller late shipping %`
measure for it.

The finished report has four pages (Overview, Delivery and customer experience,
Sellers and regions, Data quality and method); screenshots are in
[`docs/img/`](../docs/img).

## 6. Finish

* Save as `powerbi/olist_sales.pbix`.
* Export with **File > Export > Export to PDF** to `docs/olist_sales_report.pdf`.
* Screenshots of each page at 1920x1080, and the Overview as *Manager South*,
  in `docs/img/`.
