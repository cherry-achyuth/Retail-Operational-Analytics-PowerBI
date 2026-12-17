# Operational KPI Definitions

All operational KPIs are defined consistently across Python (`src/transform.py`), SQL Server (`database/05_reporting_views.sql`), and Power BI (`powerbi/dax_measures.md`).

---

## Key Business Assumptions

1. **Order Grain**: Each row in `staging.Orders` represents one unique order (`OrderID`).
2. **Revenue Recognition**: `Total Revenue` includes **only non-cancelled orders** (`OrderStatus <> 'Cancelled'`). Cancelled orders are tracked separately via `Total Cancelled Orders`, `Cancellation Rate`, and `Cancelled Order Value` (lost revenue) so they never inflate sales performance.
3. **Promised Delivery SLA**: Because raw retail order logs did not originate from a live carrier system, a transparent synthetic **5-calendar-day delivery SLA** is used (`PromisedDeliveryDate = OrderDate + 5 days`).
4. **Delivery Duration Scope**: `DeliveryDays` is calculated **only for `Delivered` orders** (`DeliveryDate - OrderDate`). `Pending`, `Processing`, `Shipped`, and `Cancelled` orders keep `DeliveryDays = NULL` so incomplete orders never skew delivery averages.
5. **Eligible Orders for Delivery Success Rate**: Only orders that have reached a terminal outcome (`Delivered` or `Cancelled`) are counted in the denominator (`Eligible Orders = Delivered Orders + Cancelled Orders`). Orders currently in flight (`Pending`, `Processing`, `Shipped`) are excluded from the denominator so active orders are not penalized as failures.

---

## KPI Catalog

### 1. Total Orders
- **Definition**: Total count of valid orders placed across all statuses.
- **Formula**:
  `Total Orders = COUNT(OrderID)`
- **Business Purpose**: Measures overall customer demand and operational workload.

### 2. Total Revenue
- **Definition**: Net realized order value across all non-cancelled orders.
- **Formula**:
  `Total Revenue = SUM(OrderValue) WHERE OrderStatus <> 'Cancelled'`
  where `OrderValue = (Quantity * UnitPrice) - Discount`.
- **Business Purpose**: Tracks top-line net sales without counting cancelled revenue.

### 3. Total Delivered Orders
- **Definition**: Count of orders successfully delivered to customers.
- **Formula**:
  `Total Delivered Orders = COUNT(OrderID) WHERE OrderStatus = 'Delivered'`
- **Business Purpose**: Measures completed fulfilment volume.

### 4. Total Cancelled Orders
- **Definition**: Count of orders cancelled before delivery.
- **Formula**:
  `Total Cancelled Orders = COUNT(OrderID) WHERE OrderStatus = 'Cancelled'`
- **Business Purpose**: Monitors lost demand and potential stock, pricing, or fulfilment friction.

### 5. Pending Orders
- **Definition**: Count of open orders awaiting fulfilment or dispatch (`Pending` and `Processing` statuses).
- **Formula**:
  `Pending Orders = COUNT(OrderID) WHERE OrderStatus IN ('Pending', 'Processing')`
  *(Note: When reporting strictly `OrderStatus = 'Pending'` vs. combined pre-shipment queue, both `Pending` and `Processing` represent unshipped operational backlog.)*
- **Business Purpose**: Tracks warehouse queue pressure and orders needing dispatch action.

### 6. Delivery Success Rate (%)
- **Definition**: Percentage of completed-lifecycle orders (`Delivered` + `Cancelled`) that were successfully delivered.
- **Formula**:
  `Delivery Success Rate = (Total Delivered Orders / (Total Delivered Orders + Total Cancelled Orders)) * 100`
- **Business Purpose**: Measures fulfilment reliability once an order reaches a final outcome.

### 7. Cancellation Rate (%)
- **Definition**: Percentage of all placed orders that ended in cancellation.
- **Formula**:
  `Cancellation Rate = (Total Cancelled Orders / Total Orders) * 100`
- **Business Purpose**: Highlights customer drop-off, stockouts, or problematic regions/products.

### 8. Average Delivery Time (Days)
- **Definition**: Mean calendar days from `OrderDate` to `DeliveryDate` for delivered orders.
- **Formula**:
  `Average Delivery Time = AVG(DeliveryDays) WHERE OrderStatus = 'Delivered' AND DeliveryDays IS NOT NULL`
- **Business Purpose**: Benchmarks carrier and regional transit speed against the 5-day SLA.

### 9. Delayed Delivery Count
- **Definition**: Count of delivered orders that arrived after `PromisedDeliveryDate` (`DeliveryDays > 5`).
- **Formula**:
  `Delayed Delivery Count = COUNT(OrderID) WHERE OrderStatus = 'Delivered' AND IsDelayed = 1`
- **Business Purpose**: Quantifies SLA breaches requiring logistics root-cause investigation.

### 10. On-Time Delivery Rate (%)
- **Definition**: Percentage of delivered orders arriving on or before `PromisedDeliveryDate` (`DeliveryDays <= 5`).
- **Formula**:
  `On-Time Delivery Rate = (Orders Delivered On or Before PromisedDeliveryDate / Eligible Delivered Orders) * 100`
  where `Eligible Delivered Orders = Total Delivered Orders (with valid DeliveryDate and PromisedDeliveryDate)`.
- **Business Purpose**: Primary logistics SLA compliance metric.

### 11. Average Order Value (AOV)
- **Definition**: Average net revenue per non-cancelled order.
- **Formula**:
  `Average Order Value = Total Revenue / Distinct Non-Cancelled Order Count`
- **Business Purpose**: Tracks basket size and pricing/discount effectiveness.

### 12. Regional Revenue
- **Definition**: Net realized revenue (`OrderStatus <> 'Cancelled'`) grouped by `Region`.
- **Formula**:
  `Regional Revenue = SUM(OrderValue) WHERE OrderStatus <> 'Cancelled' GROUP BY Region`
- **Business Purpose**: Compares geographic market contribution and balances regional store/warehouse capacity.
