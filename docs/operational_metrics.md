# Operational Metrics & Exception Framework

This guide summarizes how operational performance and exceptions are monitored in SQL Server and Power BI.

---

## 1. Core Operational KPI Summary

| Metric | SQL View / Column | Target / Benchmark | Interpretation |
|---|---|---|---|
| **Total Orders** | `COUNT(OrderID)` | Growth MoM | Overall demand volume |
| **Total Revenue** | `SUM(OrderValue)` (`OrderStatus <> 'Cancelled'`) | Maximize net sales | Realized revenue excluding cancellations |
| **Delivery Success Rate** | `Delivered / (Delivered + Cancelled)` | `>= 90%` | Fulfilment completion reliability |
| **Cancellation Rate** | `Cancelled / Total Orders` | `<= 10%` | Order attrition / stockout friction |
| **On-Time Delivery Rate** | `On-Time Delivered / Delivered` | `>= 88%` | Compliance with 5-day SLA |
| **Average Delivery Time** | `AVG(DeliveryDays)` (`Delivered` only) | `<= 4.0 days` | End-to-end transit speed |

---

## 2. Operational Exception Rules (`reporting.vw_OperationalExceptions`)

Exceptions are evaluated deterministically against `SnapshotDate = MAX(OrderDate)` in `staging.Orders`:

| Exception Type | SQL Condition | Severity | Operational Action |
|---|---|---|---|
| **Delayed Delivery** | `OrderStatus = 'Delivered' AND IsDelayed = 1` (`DeliveryDays > 5`) | `High` if `>= 4` days late, else `Medium` | Audit regional carrier transit times |
| **Aged Pending Order** | `OrderStatus IN ('Pending', 'Processing') AND DATEDIFF(DAY, OrderDate, SnapshotDate) > 5` | `High` | Escalate to warehouse dispatch team |
| **Overdue In-Transit** | `OrderStatus = 'Shipped' AND PromisedDeliveryDate < SnapshotDate` | `High` | Track carrier shipment status immediately |
| **Cancelled Order** | `OrderStatus = 'Cancelled'` | `Medium` | Review cancellation drivers by product/region |

---

## 3. Sample Observed Findings (Seed = 42 Dataset)

From running the SQL reporting views on the 10,000-order dataset:

- **Overall Status Mix**: `8,646` Delivered (`86.46%`), `1,081` Cancelled (`10.81%`), `97` Pending (`0.97%`), `91` Processing (`0.91%`), `85` Shipped (`0.85%`).
- **Best Performing Region**: **West** leads with `\$540,655.72` revenue, `92.26%` Delivery Success Rate, `93.18%` On-Time Delivery Rate, and `3.46` average delivery days.
- **Primary Operational Bottleneck**: **East** shows a `69.00%` On-Time Delivery Rate (`355` delayed orders, `5.03` avg delivery days) and an `18.60%` Cancellation Rate (`273` cancelled orders).
- **Exception Volume**: `1,168` Delayed Deliveries, `1,081` Cancelled Orders, `104` Aged Pending Orders, and `53` Overdue In-Transit Orders.
