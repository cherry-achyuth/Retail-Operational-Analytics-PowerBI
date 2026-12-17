# Business Requirements Document

## 1. Business Context

The retail operations team tracks orders, deliveries, stores, and products across multiple regions (`North`, `South`, `East`, `West`, `Central`). Previously, reporting was fragmented across disconnected CSV extracts, causing inconsistent KPI numbers, manual spreadsheet reconciliation, and delayed visibility into fulfilment bottlenecks.

---

## 2. Business Objectives

1. **Centralize Operational Data**: Consolidate order, customer, product, and store records into SQL Server.
2. **Standardize KPI Definitions**: Establish one consistent definition for Revenue, Delivery Success Rate, On-Time Delivery Rate, Cancellation Rate, and Average Delivery Time.
3. **Improve Fulfilment Visibility**: Monitor daily and monthly order trends, regional sales, and store performance.
4. **Surface Operational Exceptions**: Automatically highlight delayed deliveries, aged pending orders, overdue in-transit shipments, and high-cancellation products.
5. **Enable Self-Service BI**: Deliver an intuitive 3-page Power BI dashboard backed by clean SQL reporting views.

---

## 3. Stakeholder Questions Answered

| Stakeholder | Key Business Questions |
|---|---|
| **Operations Director** | How many orders and how much net revenue did we generate this month? Which region drives the most sales vs. cancellations? |
| **Logistics Manager** | What is our average delivery time against the 5-day SLA? Which region has the lowest On-Time Delivery Rate? |
| **Warehouse / Fulfilment Lead** | Which `Pending` or `Processing` orders have been sitting unfulfilled for more than 5 days? |
| **Merchandising / Category Analyst** | Which products generate top revenue, and which products suffer unusually high cancellation rates? |

---

## 4. Functional Scope

- **In Scope**: Synthetic 12.5-month retail dataset (~10,000 orders), Python ETL with invalid-record quarantine, SQL Server database (`staging` & `reporting` schemas), 12 operational SQL queries, 7 reporting views, documented Power BI dashboard design, Power Query steps, and DAX measures.
- **Out of Scope**: Real-time streaming, predictive ML models, automated email/SMS alerting, and Star Schema dimensional warehouse redesign (kept intentionally simple in operational 3NF/staging form).
