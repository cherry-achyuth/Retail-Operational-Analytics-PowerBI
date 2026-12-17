-- ============================================================================
-- 05_reporting_views.sql
-- Purpose: Reusable SQL Server reporting views in the 'reporting' schema
--          for Power BI dashboards, SSMS ad-hoc analysis, and exception tracking.
-- ============================================================================

USE RetailOperationalAnalytics;
GO

-- 1. Daily Order Summary
CREATE OR ALTER VIEW reporting.vw_DailyOrderSummary
AS
SELECT
    o.OrderDate,
    COUNT(o.OrderID) AS TotalOrders,
    SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END) AS DeliveredOrders,
    SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) AS CancelledOrders,
    SUM(CASE WHEN o.OrderStatus IN ('Pending', 'Processing') THEN 1 ELSE 0 END) AS PendingOrders,
    SUM(CASE WHEN o.OrderStatus = 'Shipped' THEN 1 ELSE 0 END) AS ShippedOrders,
    SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) AS TotalRevenue,
    CAST(
        SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) * 1.0
        / NULLIF(SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN 1 ELSE 0 END), 0)
    AS DECIMAL(10, 2)) AS AvgOrderValue
FROM staging.Orders AS o
GROUP BY o.OrderDate;
GO

-- 2. Monthly Sales Summary
CREATE OR ALTER VIEW reporting.vw_MonthlySales
AS
SELECT
    DATEFROMPARTS(YEAR(o.OrderDate), MONTH(o.OrderDate), 1) AS MonthStart,
    FORMAT(o.OrderDate, 'yyyy-MM') AS YearMonth,
    YEAR(o.OrderDate) AS OrderYear,
    MONTH(o.OrderDate) AS OrderMonth,
    COUNT(o.OrderID) AS TotalOrders,
    SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END) AS DeliveredOrders,
    SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) AS CancelledOrders,
    SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) AS TotalRevenue,
    SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN o.OrderValue ELSE 0 END) AS CancelledOrderValue,
    CAST(
        SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) * 1.0
        / NULLIF(SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN 1 ELSE 0 END), 0)
    AS DECIMAL(10, 2)) AS AvgOrderValue
FROM staging.Orders AS o
GROUP BY
    DATEFROMPARTS(YEAR(o.OrderDate), MONTH(o.OrderDate), 1),
    FORMAT(o.OrderDate, 'yyyy-MM'),
    YEAR(o.OrderDate),
    MONTH(o.OrderDate);
GO

-- 3. Regional Performance
CREATE OR ALTER VIEW reporting.vw_RegionalPerformance
AS
SELECT
    o.Region,
    COUNT(o.OrderID) AS TotalOrders,
    SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END) AS DeliveredOrders,
    SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) AS CancelledOrders,
    SUM(CASE WHEN o.OrderStatus IN ('Pending', 'Processing') THEN 1 ELSE 0 END) AS PendingOrders,
    SUM(CASE WHEN o.OrderStatus = 'Shipped' THEN 1 ELSE 0 END) AS ShippedOrders,
    SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) AS RegionalRevenue,
    CAST(
        SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(SUM(CASE WHEN o.OrderStatus IN ('Delivered', 'Cancelled') THEN 1 ELSE 0 END), 0)
    AS DECIMAL(5, 2)) AS DeliverySuccessRatePct,
    CAST(
        SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(o.OrderID), 0)
    AS DECIMAL(5, 2)) AS CancellationRatePct,
    CAST(
        SUM(CASE WHEN o.OrderStatus = 'Delivered' AND o.IsDelayed = 0 THEN 1 ELSE 0 END) * 100.0
        / NULLIF(SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END), 0)
    AS DECIMAL(5, 2)) AS OnTimeDeliveryRatePct,
    SUM(CASE WHEN o.OrderStatus = 'Delivered' AND o.IsDelayed = 1 THEN 1 ELSE 0 END) AS DelayedOrders,
    CAST(AVG(CASE WHEN o.OrderStatus = 'Delivered' THEN o.DeliveryDays * 1.0 END) AS DECIMAL(5, 2)) AS AvgDeliveryDays
FROM staging.Orders AS o
GROUP BY o.Region;
GO

-- 4. Product Performance
CREATE OR ALTER VIEW reporting.vw_ProductPerformance
AS
SELECT
    p.ProductID,
    p.ProductName,
    p.Category,
    p.SubCategory,
    p.UnitPrice AS CatalogUnitPrice,
    COUNT(o.OrderID) AS TotalOrders,
    COALESCE(SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.Quantity ELSE 0 END), 0) AS UnitsSold,
    COALESCE(SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END), 0) AS TotalRevenue,
    COALESCE(SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END), 0) AS DeliveredOrders,
    COALESCE(SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END), 0) AS CancelledOrders,
    CAST(
        COALESCE(SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END), 0) * 100.0
        / NULLIF(COUNT(o.OrderID), 0)
    AS DECIMAL(5, 2)) AS CancellationRatePct
FROM staging.Products AS p
LEFT JOIN staging.Orders AS o
    ON p.ProductID = o.ProductID
GROUP BY p.ProductID, p.ProductName, p.Category, p.SubCategory, p.UnitPrice;
GO

-- 5. Delivery Performance
CREATE OR ALTER VIEW reporting.vw_DeliveryPerformance
AS
SELECT
    o.Region,
    s.StoreID,
    s.StoreName,
    COUNT(o.OrderID) AS DeliveredOrders,
    SUM(CASE WHEN o.IsDelayed = 0 THEN 1 ELSE 0 END) AS OnTimeOrders,
    SUM(CASE WHEN o.IsDelayed = 1 THEN 1 ELSE 0 END) AS DelayedOrders,
    CAST(
        SUM(CASE WHEN o.IsDelayed = 0 THEN 1 ELSE 0 END) * 100.0 / NULLIF(COUNT(o.OrderID), 0)
    AS DECIMAL(5, 2)) AS OnTimeDeliveryRatePct,
    CAST(AVG(o.DeliveryDays * 1.0) AS DECIMAL(5, 2)) AS AvgDeliveryDays,
    MIN(o.DeliveryDays) AS MinDeliveryDays,
    MAX(o.DeliveryDays) AS MaxDeliveryDays
FROM staging.Orders AS o
INNER JOIN staging.Stores AS s
    ON o.StoreID = s.StoreID
WHERE o.OrderStatus = 'Delivered'
  AND o.DeliveryDays IS NOT NULL
GROUP BY o.Region, s.StoreID, s.StoreName;
GO

-- 6. Order Status Summary
CREATE OR ALTER VIEW reporting.vw_OrderStatusSummary
AS
SELECT
    o.OrderStatus,
    COUNT(o.OrderID) AS OrderCount,
    SUM(o.OrderValue) AS TotalOrderValue,
    CAST(COUNT(o.OrderID) * 100.0 / NULLIF(SUM(COUNT(o.OrderID)) OVER (), 0) AS DECIMAL(5, 2)) AS OrderSharePct
FROM staging.Orders AS o
GROUP BY o.OrderStatus;
GO

-- 7. Operational Exceptions
CREATE OR ALTER VIEW reporting.vw_OperationalExceptions
AS
WITH SnapshotRef AS (
    SELECT MAX(OrderDate) AS SnapshotDate FROM staging.Orders
)
SELECT
    o.OrderID,
    o.Region,
    o.StoreID,
    s.StoreName,
    o.ProductID,
    p.ProductName,
    p.Category,
    o.CustomerID,
    o.OrderDate,
    o.PromisedDeliveryDate,
    o.OrderStatus,
    o.DeliveryDate,
    o.DeliveryDays AS DeliveryDuration,
    o.OrderValue,
    CASE
        WHEN o.OrderStatus = 'Delivered' AND o.IsDelayed = 1
            THEN DATEDIFF(DAY, o.PromisedDeliveryDate, o.DeliveryDate)
        WHEN o.OrderStatus IN ('Pending', 'Processing', 'Shipped')
            THEN DATEDIFF(DAY, o.OrderDate, ref.SnapshotDate)
        ELSE NULL
    END AS ExceptionAgeDays,
    CASE
        WHEN o.OrderStatus = 'Delivered' AND o.IsDelayed = 1 THEN 'Delayed Delivery'
        WHEN o.OrderStatus IN ('Pending', 'Processing') AND DATEDIFF(DAY, o.OrderDate, ref.SnapshotDate) > 5 THEN 'Aged Pending Order'
        WHEN o.OrderStatus = 'Shipped' AND o.PromisedDeliveryDate < ref.SnapshotDate THEN 'Overdue In-Transit'
        WHEN o.OrderStatus = 'Cancelled' THEN 'Cancelled Order'
    END AS ExceptionType,
    CASE
        WHEN o.OrderStatus IN ('Pending', 'Processing') AND DATEDIFF(DAY, o.OrderDate, ref.SnapshotDate) > 5 THEN 'High'
        WHEN o.OrderStatus = 'Shipped' AND o.PromisedDeliveryDate < ref.SnapshotDate THEN 'High'
        WHEN o.OrderStatus = 'Delivered' AND o.IsDelayed = 1 AND DATEDIFF(DAY, o.PromisedDeliveryDate, o.DeliveryDate) >= 4 THEN 'High'
        ELSE 'Medium'
    END AS ExceptionSeverity
FROM staging.Orders AS o
CROSS JOIN SnapshotRef AS ref
INNER JOIN staging.Stores AS s
    ON o.StoreID = s.StoreID
INNER JOIN staging.Products AS p
    ON o.ProductID = p.ProductID
WHERE
    (o.OrderStatus = 'Delivered' AND o.IsDelayed = 1)
    OR (o.OrderStatus IN ('Pending', 'Processing') AND DATEDIFF(DAY, o.OrderDate, ref.SnapshotDate) > 5)
    OR (o.OrderStatus = 'Shipped' AND o.PromisedDeliveryDate < ref.SnapshotDate)
    OR (o.OrderStatus = 'Cancelled');
GO
