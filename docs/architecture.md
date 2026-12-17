# System Architecture

## Overview

The **Retail Operational Analytics & Power BI Reporting** solution centralizes scattered operational CSV extracts into a structured Microsoft SQL Server database (`RetailOperationalAnalytics`) with a reusable SQL reporting layer and an interactive 3-page Power BI dashboard.

---

## Architecture Flow

```text
+-----------------------+      +-----------------------------+      +------------------------------------+
|   CSV Source Layer    | ---> |   Python ETL (Pandas)       | ---> |  SQL Server (RetailOperational     |
|   data/raw/           |      |   src/extract.py            |      |  Analytics)                        |
|   - Orders.csv        |      |   src/transform.py          |      |                                    |
|   - Customers.csv     |      |   src/pipeline.py           |      |  [staging] Schema (Base Tables)    |
|   - Products.csv      |      |                             |      |  - staging.Stores                  |
|   - Stores.csv        |      |   Outputs to data/processed |      |  - staging.Customers               |
+-----------------------+      |   - *_cleaned.csv           |      |  - staging.Products                |
                               |   - rejected_orders.csv     |      |  - staging.Orders                  |
                               +-----------------------------+      |                                    |
                                                                    |  [reporting] Schema (SQL Views)    |
                                                                    |  - vw_DailyOrderSummary            |
                                                                    |  - vw_MonthlySales                 |
                                                                    |  - vw_RegionalPerformance          |
                                                                    |  - vw_ProductPerformance           |
                                                                    |  - vw_DeliveryPerformance          |
                                                                    |  - vw_OrderStatusSummary           |
                                                                    |  - vw_OperationalExceptions        |
                                                                    +-----------------+------------------+
                                                                                      |
                                                                                      v
                                                                    +------------------------------------+
                                                                    |  Power BI Desktop & Excel          |
                                                                    |  - Page 1: Executive Overview      |
                                                                    |  - Page 2: Delivery Performance    |
                                                                    |  - Page 3: Operational Exceptions  |
                                                                    +------------------------------------+
```

---

## Layer Responsibilities

1. **Source Layer (`data/raw/`)**:
   - Preserves original CSV extracts (`Orders.csv`, `Customers.csv`, `Products.csv`, `Stores.csv`) untouched for auditability and reproducibility.
2. **Python Processing Layer (`src/`)**:
   - Validates schemas (`extract.py`), standardizes statuses and data types, computes `OrderValue`, `DeliveryDays` (delivered orders only), and `IsDelayed`, quarantines invalid rows to `data/processed/rejected_orders.csv`, and loads clean records into SQL Server using parameterized `pyodbc` / SQLAlchemy queries without duplicating rows on rerun (`pipeline.py`).
3. **Database Layer (`RetailOperationalAnalytics`)**:
   - **`staging` schema**: Normalized operational tables with primary keys, foreign keys, check constraints, and reporting indexes.
   - **`reporting` schema**: Seven reusable T-SQL views that standardize KPI logic and exception detection in one place.
4. **BI & Consumption Layer (`powerbi/`)**:
   - Power BI Desktop connects via **Import** mode to SQL Server, applies Power Query hygiene, builds relationships with `DimDate`, and exposes DAX measures across three operational pages.
