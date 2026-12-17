# Retail Operational Analytics & Power BI Reporting Dashboard

A practical, beginner-friendly **Data Analyst – Data Modelling & BI** portfolio project demonstrating end-to-end operational analytics using **Python (Pandas, SQLAlchemy, pyodbc)**, **Microsoft SQL Server (T-SQL views & operational queries)**, **Power Query**, **DAX**, and **Power BI Desktop**.

---

## Business Problem

A multi-region retail company tracks orders, customers, products, and stores across disconnected CSV extracts. Operations managers lack a single source of truth to monitor:

- Daily and monthly order & sales trends
- Order fulfilment reliability and delivery SLA performance
- Regional and store-level bottlenecks
- Operational exceptions (delayed deliveries, aged pending orders, and high-cancellation products)

This project centralizes raw CSV extracts into **SQL Server**, validates and enriches records in **Python**, exposes reusable **T-SQL reporting views**, and documents a **3-page Power BI dashboard** with standardized **KPIs** and **DAX measures**.

---

## Tech Stack

- **Database**: Microsoft SQL Server & SQL Server Management Studio (SSMS)
- **ETL & Validation**: Python, Pandas, SQLAlchemy, pyodbc, python-dotenv
- **Testing**: pytest
- **BI & Reporting**: Power BI Desktop, Power Query (M), DAX, Excel
- **Version Control**: Git & GitHub

---

## Project Structure

```text
Retail-Operational-Analytics-PowerBI/
│
├── data/
│   ├── raw/                        # Original synthetic CSV extracts (Orders, Customers, Products, Stores)
│   └── processed/                  # Cleaned CSVs + rejected_orders.csv quarantine output
│
├── database/
│   ├── 01_create_database.sql      # Creates RetailOperationalAnalytics DB and staging/reporting schemas
│   ├── 02_create_tables.sql        # Creates staging tables, PK/FK/CHECK constraints, and indexes
│   ├── 03_insert_sample_data.sql   # Small idempotent sample rows for quick SSMS testing
│   ├── 04_operational_queries.sql  # 12 documented operational T-SQL analysis queries
│   └── 05_reporting_views.sql      # 7 reusable reporting views in the reporting schema
│
├── src/
│   ├── config.py                   # Environment-based SQL Server connection & logging config
│   ├── generate_data.py            # Synthetic dataset generator (fixed seed = 42)
│   ├── extract.py                  # CSV extraction and required-column schema validation
│   ├── transform.py                # Cleaning, status normalization, derived KPIs, invalid-row quarantine
│   └── pipeline.py                 # Idempotent parameterized loader to SQL Server
│
├── powerbi/
│   ├── dashboard_design.md         # 3-page Power BI layout, visuals, slicers, and color guide
│   ├── dax_measures.md             # DimDate + documented DAX formulas in plain English
│   ├── power_query_steps.md        # Step-by-step SQL Server import & Power Query steps
│   └── kpi_definitions.md          # Formal formulas and business assumptions for all 12 KPIs
│
├── docs/
│   ├── architecture.md             # System architecture diagram and layer responsibilities
│   ├── business_requirements.md    # Stakeholder questions and functional scope
│   ├── data_dictionary.md          # Table schemas, data types, and synthetic dataset notes
│   └── operational_metrics.md      # Exception rules and observed dataset insights
│
├── tests/
│   └── test_transform.py           # Unit tests for schema validation, cleaning, and rejection logic
│
├── logs/                           # Pipeline execution logs
├── .env.example                    # Template for SQL Server environment variables
├── .gitignore
├── requirements.txt
├── README.md
└── run_project.bat                 # One-click runner for tests, data generation, and ETL load
```

---

## Dataset Summary (Synthetic)

Generated deterministically via `src/generate_data.py` (`RANDOM_SEED = 42`):

- **Stores (`Stores.csv`)**: 5 regional stores across `North`, `South`, `East`, `West`, and `Central`
- **Customers (`Customers.csv`)**: 500 customers across `Consumer`, `Corporate`, and `Small Business` segments
- **Products (`Products.csv`)**: 50 products across 5 categories
- **Orders (`Orders.csv`)**: 10,015 raw rows spanning **Dec 2025 – Dec 2026** (10,000 valid operational orders + 15 intentional data-quality error rows quarantined into `data/processed/rejected_orders.csv`)

---

## Quick Start

### 1. Install Dependencies
```bash
pip install -r requirements.txt
```

### 2. Configure SQL Server Connection
Copy `.env.example` to `.env`:
- **Windows Authentication (Recommended locally)**:
  ```env
  DB_SERVER=localhost
  DB_NAME=RetailOperationalAnalytics
  DB_AUTH_TYPE=windows
  DB_USER=
  DB_PASSWORD=
  DB_DRIVER=ODBC Driver 18 for SQL Server
  DB_TRUST_SERVER_CERTIFICATE=yes
  ```
- **SQL Server Authentication**: Set `DB_AUTH_TYPE=sql` and fill in `DB_USER` and `DB_PASSWORD`.

### 3. Run the Project
Run the automated batch script:
```bat
run_project.bat
```
Or run steps individually:
```bash
pytest -v
python -m src.generate_data
python -m src.pipeline
```

### 4. Explore SQL Queries & Views in SSMS
1. Open SSMS and connect to `localhost`.
2. Open [04_operational_queries.sql](database/04_operational_queries.sql) to run the 12 operational analyses.
3. Query any of the 7 views in `reporting.*`:
   - `reporting.vw_DailyOrderSummary`
   - `reporting.vw_MonthlySales`
   - `reporting.vw_RegionalPerformance`
   - `reporting.vw_ProductPerformance`
   - `reporting.vw_DeliveryPerformance`
   - `reporting.vw_OrderStatusSummary`
   - `reporting.vw_OperationalExceptions`

### 5. Build the Power BI Dashboard
Follow the step-by-step guides in `powerbi/`:
1. [power_query_steps.md](powerbi/power_query_steps.md) — Connect Power BI Desktop to SQL Server and configure relationships.
2. [dax_measures.md](powerbi/dax_measures.md) — Add `DimDate` and the 11 core DAX measures.
3. [dashboard_design.md](powerbi/dashboard_design.md) — Assemble the 3 report pages (**Executive Operations Overview**, **Delivery Performance**, **Operational Exceptions**).

---

## Key Operational Insights (From the Dataset)

- **Fulfilment Mix**: `86.46%` Delivered (`8,646`), `10.81%` Cancelled (`1,081`), and `2.73%` In-Flight (`273` Pending/Processing/Shipped).
- **Regional Contrast**: **West** achieves a `93.18%` On-Time Delivery Rate (`3.46` avg days) and `$540,655.72` revenue, whereas **East** is the primary bottleneck with `69.00%` On-Time Delivery (`5.03` avg days, `355` delayed orders) and an `18.60%` cancellation rate.
- **Exception Tracking**: `reporting.vw_OperationalExceptions` isolates `1,168` Delayed Deliveries, `1,081` Cancelled Orders, `104` Aged Pending Orders (`> 5` days open), and `53` Overdue In-Transit Orders for immediate operations follow-up.
