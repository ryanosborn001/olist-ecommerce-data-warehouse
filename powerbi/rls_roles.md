# Power BI roles

All filters are on the `dim_seller` table. These match the PostgreSQL roles and
policies in the warehouse (`olist_dbt/macros/security.sql`, seed `region_access`).

| Power BI role | PostgreSQL role | `dim_seller` DAX filter |
|---|---|---|
| Head office | `head_office` | none |
| Manager Southeast | `manager_southeast` | `[region] = "Southeast"` |
| Manager South | `manager_south` | `[region] = "South"` |
| Manager Northeast | `manager_northeast` | `[region] = "Northeast"` |
| Manager Central-West | `manager_central_west` | `[region] = "Central-West"` |
| Manager North | `manager_north` | `[region] = "North"` |
