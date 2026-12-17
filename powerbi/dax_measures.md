# DAX Measures & Data Model Reference

Create a dedicated measure table (e.g., `_Measures` via **Enter Data**) in Power BI Desktop to keep all operational KPIs organized in one place.

---

## Supporting Date Table (`DimDate`)

Create a calculated table in Power BI (**Modeling -> New table**) and mark it as a Date Table (`DimDate[Date]`):

```dax
DimDate =
ADDCOLUMNS (
    CALENDAR ( MIN ( 'staging Orders'[OrderDate] ), MAX ( 'staging Orders'[OrderDate] ) ),
    "Year", YEAR ( [Date] ),
    "MonthNumber", MONTH ( [Date] ),
    "MonthName", FORMAT ( [Date], "MMM" ),
    "YearMonth", FORMAT ( [Date], "yyyy-MM" ),
    "YearMonthLabel", FORMAT ( [Date], "MMM yyyy" ),
    "Quarter", "Q" & FORMAT ( [Date], "Q" )
)
```

Sort `YearMonthLabel` by `YearMonth` (or `MonthName` by `MonthNumber`) so monthly trend charts display chronologically.

---

## Core Operational Measures

### 1. Total Orders
```dax
Total Orders =
DISTINCTCOUNT ( 'staging Orders'[OrderID] )
```
- **Plain-English Explanation**: Counts every unique order in the current filter context regardless of status. Using `DISTINCTCOUNT` on `OrderID` guarantees no double counting.

### 2. Total Revenue
```dax
Total Revenue =
CALCULATE (
    SUM ( 'staging Orders'[OrderValue] ),
    'staging Orders'[OrderStatus] <> "Cancelled"
)
```
- **Plain-English Explanation**: Sums `OrderValue` (`Quantity * UnitPrice - Discount`) while excluding `Cancelled` orders, because cancelled orders do not produce realized revenue.

### 3. Total Delivered Orders
```dax
Total Delivered Orders =
CALCULATE (
    [Total Orders],
    'staging Orders'[OrderStatus] = "Delivered"
)
```
- **Plain-English Explanation**: Filters `[Total Orders]` to include only orders whose status is `"Delivered"`.

### 4. Total Cancelled Orders
```dax
Total Cancelled Orders =
CALCULATE (
    [Total Orders],
    'staging Orders'[OrderStatus] = "Cancelled"
)
```
- **Plain-English Explanation**: Filters `[Total Orders]` to count only orders that were cancelled.

### 5. Pending Orders
```dax
Pending Orders =
CALCULATE (
    [Total Orders],
    'staging Orders'[OrderStatus] IN { "Pending", "Processing" }
)
```
- **Plain-English Explanation**: Counts open pre-shipment orders (`Pending` and `Processing`) that have not yet been dispatched to a carrier.

### 6. Delivery Success Rate
```dax
Delivery Success Rate =
VAR DeliveredCount = [Total Delivered Orders]
VAR CancelledCount = [Total Cancelled Orders]
VAR EligibleOrders = DeliveredCount + CancelledCount
RETURN
    DIVIDE ( DeliveredCount, EligibleOrders, 0 )
```
- **Plain-English Explanation**: Divides delivered orders by completed-outcome orders (`Delivered + Cancelled`), leaving in-flight orders (`Pending`, `Processing`, `Shipped`) out of the denominator. Format as **Percentage (0.0%)**.

### 7. Cancellation Rate
```dax
Cancellation Rate =
DIVIDE ( [Total Cancelled Orders], [Total Orders], 0 )
```
- **Plain-English Explanation**: Divides cancelled orders by total orders placed to show the share of orders lost to cancellations. Format as **Percentage (0.0%)**.

### 8. Average Delivery Time
```dax
Average Delivery Time =
CALCULATE (
    AVERAGE ( 'staging Orders'[DeliveryDays] ),
    'staging Orders'[OrderStatus] = "Delivered",
    NOT ISBLANK ( 'staging Orders'[DeliveryDays] )
)
```
- **Plain-English Explanation**: Calculates the mean number of calendar days between `OrderDate` and `DeliveryDate` across delivered orders only. Format as **Decimal Number (0.00)**.

### 9. Delayed Orders
```dax
Delayed Orders =
CALCULATE (
    [Total Orders],
    'staging Orders'[OrderStatus] = "Delivered",
    'staging Orders'[IsDelayed] = 1
)
```
- **Plain-English Explanation**: Counts delivered orders where `DeliveryDate > PromisedDeliveryDate` (i.e., `DeliveryDays > 5`, flagged as `IsDelayed = 1`).

### 10. On-Time Delivery Rate
```dax
On-Time Delivery Rate =
VAR EligibleDelivered =
    CALCULATE (
        [Total Orders],
        'staging Orders'[OrderStatus] = "Delivered",
        NOT ISBLANK ( 'staging Orders'[DeliveryDays] )
    )
VAR OnTimeDelivered =
    CALCULATE (
        [Total Orders],
        'staging Orders'[OrderStatus] = "Delivered",
        'staging Orders'[IsDelayed] = 0
    )
RETURN
    DIVIDE ( OnTimeDelivered, EligibleDelivered, 0 )
```
- **Plain-English Explanation**: Measures the percentage of delivered orders that arrived on or before the 5-day promised delivery date (`IsDelayed = 0`). Format as **Percentage (0.0%)**.

### 11. Average Order Value
```dax
Average Order Value =
VAR NonCancelledOrders =
    CALCULATE (
        [Total Orders],
        'staging Orders'[OrderStatus] <> "Cancelled"
    )
RETURN
    DIVIDE ( [Total Revenue], NonCancelledOrders, 0 )
```
- **Plain-English Explanation**: Divides net realized revenue by the count of non-cancelled orders so cancelled orders do not drag down or distort the average basket size. Format as **Currency ($#,##0.00)**.

---

## Exception Analysis Measures (Page 3)

### Total Operational Exceptions
```dax
Total Operational Exceptions =
DISTINCTCOUNT ( 'reporting vw_OperationalExceptions'[OrderID] )
```
- **Plain-English Explanation**: Counts unique exception orders surfaced by `reporting.vw_OperationalExceptions` (Delayed Deliveries, Aged Pending Orders, Overdue In-Transit Orders, and Cancelled Orders).

### Cancelled Order Value (Lost Revenue)
```dax
Cancelled Order Value =
CALCULATE (
    SUM ( 'staging Orders'[OrderValue] ),
    'staging Orders'[OrderStatus] = "Cancelled"
)
```
- **Plain-English Explanation**: Quantifies the gross revenue impact of cancelled orders.
