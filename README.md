# End-to-End SQL Data Warehouse

A MySQL data warehouse project that transforms CRM and ERP CSV extracts into
business-ready reporting views using a Bronze, Silver, and Gold architecture.

## Architecture

```text
CRM / ERP CSV files → Bronze → Silver → Gold
                     Raw      Cleaned    Reporting views
```

| Layer | Purpose |
|---|---|
| Bronze | Loads raw CRM and ERP CSV data without business transformations. |
| Silver | Cleans, standardizes, validates, and integrates source data. |
| Gold | Provides customer and product dimensions plus a sales fact view for reporting. |

## Gold Data Model

| Object | Description |
|---|---|
| `gold.dim_customers` | Customer, demographic, and location attributes. |
| `gold.dim_products` | Current product, category, and maintenance attributes. |
| `gold.fact_sales` | Sales order-line measures linked to customer and product dimensions. |

## Project Structure

```text
datasets/              Source CRM and ERP CSV files
scripts/
  bronze/              Raw table creation and CSV loading
  silver/              Cleansing and transformation procedure
  gold/                Reporting-view definitions
  error_handling/      Error-log database and table setup
tests/                 Silver-layer quality checks
docs/                  Data catalog and draw.io diagrams
```

## Run Order

1. Run `scripts/init_database.sql`.
2. Run `scripts/error_handling/create_error_log.sql`.
3. Run Bronze table creation and loading scripts.
4. Run Silver table creation, then `scripts/silver/load_silver_tables.sql`.
5. Run `scripts/gold/create_gold_views.sql`.
6. Run `tests/quality_checks_for_silver_layer.sql`.

> `init_database.sql` recreates the Bronze, Silver, and Gold databases. Run it
> only when it is safe to remove their existing data.

## Operations and Quality

- Bronze loads use `LOAD DATA LOCAL INFILE` with row counts and duration output.
- Silver transformations run through `usp_load_silver`, with per-table timing
  and SQL error logging to `error_db.error_log`.
- Quality checks validate identifiers, standardized attributes, sales measures,
  dates, and key relationships after the Silver load.

## Documentation

- [Gold data catalog](docs/data_catalog.md)
- [Warehouse data-flow diagram](docs/data_flow_diagram.drawio)
- [ETL transformation diagram](docs/etl_transformation_diagram.drawio)
