-- ============================================================================
-- 04_operational_queries.sql
-- Purpose: Operational SQL analysis queries covering daily orders, sales
--          performance, fulfilment, delivery SLAs, regional/product trends,
--          and exception analysis.
-- ============================================================================

USE RetailOperationalAnalytics;
GO

-- ----------------------------------------------------------------------------
-- 1. Daily Order Count
-- Business Purpose: Track daily order intake volume, delivered orders, and
--                   net revenue (excluding cancelled orders) to spot spikes.
-- ----------------------------------------------------------------------------
SELECT
    o.OrderDate,
    COUNT(o.OrderID) AS TotalOrders,
    SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END) AS DeliveredOrders,
    SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) AS CancelledOrders,
    SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) AS NetRevenue
FROM staging.Orders AS o
GROUP BY o.OrderDate
ORDER BY o.OrderDate DESC;
GO

-- ----------------------------------------------------------------------------
-- 2. Monthly Sales Revenue (with Month-over-Month Growth using CTE + LAG)
-- Business Purpose: Measure monthly revenue trends and month-over-month %
--                   change for management review.
-- ----------------------------------------------------------------------------
WITH MonthlyRevenue AS (
    SELECT
        DATEFROMPARTS(YEAR(o.OrderDate), MONTH(o.OrderDate), 1) AS MonthStart,
        FORMAT(o.OrderDate, 'yyyy-MM') AS YearMonth,
        COUNT(o.OrderID) AS TotalOrders,
        SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) AS TotalRevenue
    FROM staging.Orders AS o
    GROUP BY DATEFROMPARTS(YEAR(o.OrderDate), MONTH(o.OrderDate), 1), FORMAT(o.OrderDate, 'yyyy-MM')
)
SELECT
    YearMonth,
    TotalOrders,
    TotalRevenue,
    LAG(TotalRevenue) OVER (ORDER BY MonthStart) AS PrevMonthRevenue,
    CAST(
        CASE
            WHEN LAG(TotalRevenue) OVER (ORDER BY MonthStart) IS NULL THEN NULL
            WHEN LAG(TotalRevenue) OVER (ORDER BY MonthStart) = 0 THEN NULL
            ELSE ((TotalRevenue - LAG(TotalRevenue) OVER (ORDER BY MonthStart)) * 100.0)
                 / LAG(TotalRevenue) OVER (ORDER BY MonthStart)
        END
    AS DECIMAL(6, 2)) AS MoMRevenueGrowthPct
FROM MonthlyRevenue
ORDER BY MonthStart;
GO

-- ----------------------------------------------------------------------------
-- 3. Revenue by Region (with % Share of Total Revenue via Window Function)
-- Business Purpose: Compare regional sales contribution and order volume.
-- ----------------------------------------------------------------------------
SELECT
    o.Region,
    COUNT(o.OrderID) AS TotalOrders,
    SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) AS RegionalRevenue,
    CAST(
        SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) * 100.0
        / NULLIF(SUM(SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END)) OVER (), 0)
    AS DECIMAL(5, 2)) AS RevenueSharePct
FROM staging.Orders AS o
GROUP BY o.Region
ORDER BY RegionalRevenue DESC;
GO

-- ----------------------------------------------------------------------------
-- 4. Revenue by Product (LEFT JOIN ensures even zero-order items are visible)
-- Business Purpose: Evaluate revenue, units sold, and cancellation counts per
--                   catalog product without double counting.
-- ----------------------------------------------------------------------------
SELECT
    p.ProductID,
    p.ProductName,
    p.Category,
    p.SubCategory,
    COUNT(o.OrderID) AS TotalOrders,
    COALESCE(SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.Quantity ELSE 0 END), 0) AS UnitsSold,
    COALESCE(SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END), 0) AS ProductRevenue,
    COALESCE(SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END), 0) AS CancelledOrders
FROM staging.Products AS p
LEFT JOIN staging.Orders AS o
    ON p.ProductID = o.ProductID
GROUP BY p.ProductID, p.ProductName, p.Category, p.SubCategory
ORDER BY ProductRevenue DESC;
GO

-- ----------------------------------------------------------------------------
-- 5. Revenue by Store (INNER JOIN to Stores)
-- Business Purpose: Monitor store-level sales, average order value, and
--                   fulfilment execution.
-- ----------------------------------------------------------------------------
SELECT
    s.StoreID,
    s.StoreName,
    s.StoreType,
    s.City,
    s.Region,
    COUNT(o.OrderID) AS TotalOrders,
    SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) AS StoreRevenue,
    CAST(
        SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) * 1.0
        / NULLIF(SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN 1 ELSE 0 END), 0)
    AS DECIMAL(10, 2)) AS AvgOrderValue
FROM staging.Stores AS s
INNER JOIN staging.Orders AS o
    ON s.StoreID = o.StoreID
GROUP BY s.StoreID, s.StoreName, s.StoreType, s.City, s.Region
ORDER BY StoreRevenue DESC;
GO

-- ----------------------------------------------------------------------------
-- 6. Delivered versus Cancelled Orders
-- Business Purpose: Compare completed deliveries against cancellations and
--                   quantify lost revenue from cancelled orders.
-- ----------------------------------------------------------------------------
SELECT
    o.OrderStatus,
    COUNT(o.OrderID) AS OrderCount,
    SUM(o.OrderValue) AS GrossOrderValue,
    CAST(COUNT(o.OrderID) * 100.0 / SUM(COUNT(o.OrderID)) OVER () AS DECIMAL(5, 2)) AS ShareOfAllOrdersPct
FROM staging.Orders AS o
WHERE o.OrderStatus IN ('Delivered', 'Cancelled')
GROUP BY o.OrderStatus
ORDER BY OrderCount DESC;
GO

-- ----------------------------------------------------------------------------
-- 7. Delayed Delivery Analysis (Delivered after PromisedDeliveryDate)
-- Business Purpose: Identify where SLA breaches (DeliveryDays > 5) concentrate
--                   by region so logistics bottlenecks can be addressed.
-- ----------------------------------------------------------------------------
SELECT
    o.Region,
    COUNT(o.OrderID) AS DeliveredOrders,
    SUM(CASE WHEN o.IsDelayed = 1 THEN 1 ELSE 0 END) AS DelayedOrders,
    SUM(CASE WHEN o.IsDelayed = 0 THEN 1 ELSE 0 END) AS OnTimeOrders,
    CAST(
        SUM(CASE WHEN o.IsDelayed = 1 THEN 1 ELSE 0 END) * 100.0 / NULLIF(COUNT(o.OrderID), 0)
    AS DECIMAL(5, 2)) AS DelayedPct,
    CAST(
        SUM(CASE WHEN o.IsDelayed = 0 THEN 1 ELSE 0 END) * 100.0 / NULLIF(COUNT(o.OrderID), 0)
    AS DECIMAL(5, 2)) AS OnTimeDeliveryRatePct
FROM staging.Orders AS o
WHERE o.OrderStatus = 'Delivered'
GROUP BY o.Region
ORDER BY DelayedPct DESC;
GO

-- ----------------------------------------------------------------------------
-- 8. Average Delivery Duration (by Region and Store)
-- Business Purpose: Measure average, minimum, and maximum delivery days for
--                   delivered orders only.
-- ----------------------------------------------------------------------------
SELECT
    o.Region,
    s.StoreName,
    COUNT(o.OrderID) AS DeliveredOrders,
    CAST(AVG(o.DeliveryDays * 1.0) AS DECIMAL(5, 2)) AS AvgDeliveryDays,
    MIN(o.DeliveryDays) AS MinDeliveryDays,
    MAX(o.DeliveryDays) AS MaxDeliveryDays
FROM staging.Orders AS o
INNER JOIN staging.Stores AS s
    ON o.StoreID = s.StoreID
WHERE o.OrderStatus = 'Delivered'
  AND o.DeliveryDays IS NOT NULL
GROUP BY o.Region, s.StoreName
ORDER BY AvgDeliveryDays DESC;
GO

-- ----------------------------------------------------------------------------
-- 9. Pending Order Analysis (Aging Breakdown)
-- Business Purpose: Surface open Pending and Processing orders and highlight
--                   aged backlog (> 5 days since OrderDate).
-- ----------------------------------------------------------------------------
WITH SnapshotRef AS (
    SELECT MAX(OrderDate) AS SnapshotDate FROM staging.Orders
)
SELECT
    o.OrderID,
    o.Region,
    s.StoreName,
    c.CustomerName,
    o.OrderDate,
    o.PromisedDeliveryDate,
    o.OrderStatus,
    o.OrderValue,
    DATEDIFF(DAY, o.OrderDate, ref.SnapshotDate) AS DaysPending,
    CASE
        WHEN DATEDIFF(DAY, o.OrderDate, ref.SnapshotDate) > 5 THEN 'Aged (> 5 Days)'
        ELSE 'Within SLA (<= 5 Days)'
    END AS PendingBucket
FROM staging.Orders AS o
CROSS JOIN SnapshotRef AS ref
INNER JOIN staging.Stores AS s
    ON o.StoreID = s.StoreID
INNER JOIN staging.Customers AS c
    ON o.CustomerID = c.CustomerID
WHERE o.OrderStatus IN ('Pending', 'Processing')
ORDER BY DaysPending DESC, o.OrderValue DESC;
GO

-- ----------------------------------------------------------------------------
-- 10. Top-Performing Products (Top 10 by Revenue using RANK)
-- Business Purpose: Rank best-selling products for merchandising and stock
--                   planning.
-- ----------------------------------------------------------------------------
WITH ProductTotals AS (
    SELECT
        p.ProductID,
        p.ProductName,
        p.Category,
        COUNT(o.OrderID) AS OrderCount,
        SUM(o.Quantity) AS UnitsSold,
        SUM(o.OrderValue) AS NetRevenue
    FROM staging.Orders AS o
    INNER JOIN staging.Products AS p
        ON o.ProductID = p.ProductID
    WHERE o.OrderStatus <> 'Cancelled'
    GROUP BY p.ProductID, p.ProductName, p.Category
)
SELECT TOP (10)
    RANK() OVER (ORDER BY NetRevenue DESC) AS RevenueRank,
    ProductID,
    ProductName,
    Category,
    OrderCount,
    UnitsSold,
    NetRevenue
FROM ProductTotals
ORDER BY RevenueRank;
GO

-- ----------------------------------------------------------------------------
-- 11. Regional Order Performance (Full Operational Scorecard)
-- Business Purpose: Combine revenue, fulfilment success, cancellation rate,
--                   and delivery speed into one regional operations view.
-- ----------------------------------------------------------------------------
SELECT
    o.Region,
    COUNT(o.OrderID) AS TotalOrders,
    SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END) AS DeliveredOrders,
    SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) AS CancelledOrders,
    SUM(CASE WHEN o.OrderStatus IN ('Pending', 'Processing', 'Shipped') THEN 1 ELSE 0 END) AS InFlightOrders,
    SUM(CASE WHEN o.OrderStatus <> 'Cancelled' THEN o.OrderValue ELSE 0 END) AS TotalRevenue,
    CAST(
        SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(SUM(CASE WHEN o.OrderStatus IN ('Delivered', 'Cancelled') THEN 1 ELSE 0 END), 0)
    AS DECIMAL(5, 2)) AS DeliverySuccessRatePct,
    CAST(
        SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(o.OrderID), 0)
    AS DECIMAL(5, 2)) AS CancellationRatePct,
    CAST(AVG(CASE WHEN o.OrderStatus = 'Delivered' THEN o.DeliveryDays * 1.0 END) AS DECIMAL(5, 2)) AS AvgDeliveryDays
FROM staging.Orders AS o
GROUP BY o.Region
ORDER BY TotalRevenue DESC;
GO

-- ----------------------------------------------------------------------------
-- 12. Monthly Operational Trends
-- Business Purpose: Track monthly order volume, cancellation rate, on-time
--                   delivery rate, and average delivery days over time.
-- ----------------------------------------------------------------------------
SELECT
    DATEFROMPARTS(YEAR(o.OrderDate), MONTH(o.OrderDate), 1) AS MonthStart,
    FORMAT(o.OrderDate, 'yyyy-MM') AS YearMonth,
    COUNT(o.OrderID) AS TotalOrders,
    SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END) AS DeliveredOrders,
    SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) AS CancelledOrders,
    CAST(
        SUM(CASE WHEN o.OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) * 100.0 / NULLIF(COUNT(o.OrderID), 0)
    AS DECIMAL(5, 2)) AS CancellationRatePct,
    CAST(
        SUM(CASE WHEN o.OrderStatus = 'Delivered' AND o.IsDelayed = 0 THEN 1 ELSE 0 END) * 100.0
        / NULLIF(SUM(CASE WHEN o.OrderStatus = 'Delivered' THEN 1 ELSE 0 END), 0)
    AS DECIMAL(5, 2)) AS OnTimeDeliveryRatePct,
    CAST(AVG(CASE WHEN o.OrderStatus = 'Delivered' THEN o.DeliveryDays * 1.0 END) AS DECIMAL(5, 2)) AS AvgDeliveryDays
FROM staging.Orders AS o
GROUP BY DATEFROMPARTS(YEAR(o.OrderDate), MONTH(o.OrderDate), 1), FORMAT(o.OrderDate, 'yyyy-MM')
ORDER BY MonthStart;
GO
