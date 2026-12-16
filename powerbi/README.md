# Power BI report: build guide

Power BI Desktop runs on Windows only. This guide builds the report on top of the
warehouse's `marts` schema. Allow about an hour. When you are done, save the file
here as `powerbi/olist_sales.pbix` and add screenshots to `docs/img/`.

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

**Modeling > Manage roles > New**. Create these roles, each with a filter on the
`dim_seller` table (see [`rls_roles.md`](rls_roles.md) for the same list as text):

| Role | Table | DAX filter |
|---|---|---|
| Head office | `dim_seller` | *(no filter)* |
| Manager Southeast | `dim_seller` | `[region] = "Southeast"` |
| Manager South | `dim_seller` | `[region] = "South"` |
| Manager Northeast | `dim_seller` | `[region] = "Northeast"` |
| Manager Central-West | `dim_seller` | `[region] = "Central-West"` |
| Manager North | `dim_seller` | `[region] = "North"` |

The filter flows from `dim_seller` into `fct_order_items`, so each manager sees
only their region's sellers and sales. These are the same rules as the
PostgreSQL policies in the warehouse, which are tested by
`tests/test_row_level_security.py`.

**Test it:** **Modeling > View as**, pick *Manager South*. Revenue should fall
to the South figure in the table below, and the seller map should show only
PR, SC and RS. Take a screenshot of this for the README.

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

Note: `fct_orders` is filtered by customer, not seller, so delivery visuals are not
affected by the seller-region roles. Seller-side delivery (shipping on time) is on
`fct_order_items[shipped_late_by_seller]`, which the roles do filter; use the
`Seller late shipping %` measure for a manager-specific delivery view.

## 6. Finish

* Save as `powerbi/olist_sales.pbix`.
* Screenshots: Overview page, and Overview as *Manager South*. Save to
  `docs/img/powerbi-overview.png` and `docs/img/powerbi-rls-south.png`.
* Commit and push (or send them to Claude to add).
