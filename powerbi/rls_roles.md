# Power BI roles

Each manager role filters two tables, `dim_seller` and `fct_orders`. These match
the PostgreSQL roles and policies in the warehouse
(`olist_dbt/macros/security.sql`, seed `region_access`).

| Power BI role | PostgreSQL role | `dim_seller` DAX filter | `fct_orders` DAX filter |
|---|---|---|---|
| Head office | `head_office` | none | none |
| Manager Southeast | `manager_southeast` | `[region] = "Southeast"` | `CONTAINSSTRING ( [seller_regions], "\|Southeast\|" )` |
| Manager South | `manager_south` | `[region] = "South"` | `CONTAINSSTRING ( [seller_regions], "\|South\|" )` |
| Manager Northeast | `manager_northeast` | `[region] = "Northeast"` | `CONTAINSSTRING ( [seller_regions], "\|Northeast\|" )` |
| Manager Central-West | `manager_central_west` | `[region] = "Central-West"` | `CONTAINSSTRING ( [seller_regions], "\|Central-West\|" )` |
| Manager North | `manager_north` | `[region] = "North"` | `CONTAINSSTRING ( [seller_regions], "\|North\|" )` |

The `dim_seller` filter reaches `fct_order_items` through the relationship.
`fct_orders` is linked to customers, not sellers, so it has its own filter on the
hidden column `seller_regions`, which lists the regions of the sellers on each
order (for example `|South|Southeast|`). An order is visible when at least one of
its items is, the same rule as the database policy.

Checked with **Modeling > View as** and with DAX queries under each role:

| Role | Revenue (R$) | Orders |
|---|---:|---:|
| Head office | 15,815,585.46 | 98,416 |
| Manager Southeast | 12,433,615.54 | 82,361 |
| Manager South | 2,630,644.05 | 13,293 |
| Manager Northeast | 516,787.85 | 1,564 |
| Manager Central-West | 226,111.29 | 1,468 |
| Manager North | 8,426.73 | 26 |
