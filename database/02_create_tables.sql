-- ============================================================================
-- 02_create_tables.sql
-- Purpose: Create staging tables with primary keys, foreign keys, check
--          constraints, and operational query indexes.
-- ============================================================================

USE RetailOperationalAnalytics;
GO

-- 1. staging.Stores
IF OBJECT_ID(N'staging.Stores', N'U') IS NULL
BEGIN
    CREATE TABLE staging.Stores (
        StoreID     VARCHAR(20)  NOT NULL,
        StoreName   VARCHAR(100) NOT NULL,
        StoreType   VARCHAR(50)  NOT NULL,
        City        VARCHAR(50)  NOT NULL,
        Region      VARCHAR(50)  NOT NULL,
        CONSTRAINT PK_Staging_Stores PRIMARY KEY (StoreID)
    );
END;
GO

-- 2. staging.Customers
IF OBJECT_ID(N'staging.Customers', N'U') IS NULL
BEGIN
    CREATE TABLE staging.Customers (
        CustomerID   VARCHAR(20)  NOT NULL,
        CustomerName VARCHAR(100) NOT NULL,
        Email        VARCHAR(150) NULL,
        Segment      VARCHAR(50)  NOT NULL,
        City         VARCHAR(50)  NOT NULL,
        Region       VARCHAR(50)  NOT NULL,
        SignupDate   DATE         NULL,
        CONSTRAINT PK_Staging_Customers PRIMARY KEY (CustomerID)
    );
END;
GO

-- 3. staging.Products
IF OBJECT_ID(N'staging.Products', N'U') IS NULL
BEGIN
    CREATE TABLE staging.Products (
        ProductID   VARCHAR(20)    NOT NULL,
        ProductName VARCHAR(150)   NOT NULL,
        Category    VARCHAR(60)    NOT NULL,
        SubCategory VARCHAR(60)    NOT NULL,
        UnitPrice   DECIMAL(10, 2) NOT NULL,
        IsActive    BIT            NOT NULL CONSTRAINT DF_Products_IsActive DEFAULT (1),
        CONSTRAINT PK_Staging_Products PRIMARY KEY (ProductID),
        CONSTRAINT CK_Products_UnitPrice CHECK (UnitPrice >= 0)
    );
END;
GO

-- 4. staging.Orders
IF OBJECT_ID(N'staging.Orders', N'U') IS NULL
BEGIN
    CREATE TABLE staging.Orders (
        OrderID              VARCHAR(20)    NOT NULL,
        CustomerID           VARCHAR(20)    NOT NULL,
        ProductID            VARCHAR(20)    NOT NULL,
        StoreID              VARCHAR(20)    NOT NULL,
        OrderDate            DATE           NOT NULL,
        PromisedDeliveryDate DATE           NOT NULL,
        DeliveryDate         DATE           NULL,
        OrderStatus          VARCHAR(20)    NOT NULL,
        Quantity             INT            NOT NULL,
        UnitPrice            DECIMAL(10, 2) NOT NULL,
        Discount             DECIMAL(10, 2) NOT NULL CONSTRAINT DF_Orders_Discount DEFAULT (0.00),
        ShippingCost         DECIMAL(10, 2) NOT NULL CONSTRAINT DF_Orders_ShippingCost DEFAULT (0.00),
        Region               VARCHAR(50)    NOT NULL,
        DeliveryDays         INT            NULL,
        OrderValue           DECIMAL(12, 2) NOT NULL,
        IsDelayed            BIT            NULL,
        LoadedAt             DATETIME2      NOT NULL CONSTRAINT DF_Orders_LoadedAt DEFAULT (SYSUTCDATETIME()),
        CONSTRAINT PK_Staging_Orders PRIMARY KEY (OrderID),
        CONSTRAINT FK_Orders_Customers FOREIGN KEY (CustomerID) REFERENCES staging.Customers(CustomerID),
        CONSTRAINT FK_Orders_Products  FOREIGN KEY (ProductID)  REFERENCES staging.Products(ProductID),
        CONSTRAINT FK_Orders_Stores    FOREIGN KEY (StoreID)    REFERENCES staging.Stores(StoreID),
        CONSTRAINT CK_Orders_Quantity  CHECK (Quantity > 0),
        CONSTRAINT CK_Orders_UnitPrice CHECK (UnitPrice >= 0),
        CONSTRAINT CK_Orders_Discount  CHECK (Discount >= 0),
        CONSTRAINT CK_Orders_Status    CHECK (OrderStatus IN ('Pending', 'Processing', 'Shipped', 'Delivered', 'Cancelled'))
    );
END;
GO

-- Indexes for common operational reporting filters & joins
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Orders_OrderDate' AND object_id = OBJECT_ID(N'staging.Orders'))
    CREATE NONCLUSTERED INDEX IX_Orders_OrderDate ON staging.Orders (OrderDate) INCLUDE (OrderStatus, OrderValue, Region);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Orders_OrderStatus' AND object_id = OBJECT_ID(N'staging.Orders'))
    CREATE NONCLUSTERED INDEX IX_Orders_OrderStatus ON staging.Orders (OrderStatus) INCLUDE (OrderDate, DeliveryDays, IsDelayed, Region);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_Orders_Region' AND object_id = OBJECT_ID(N'staging.Orders'))
    CREATE NONCLUSTERED INDEX IX_Orders_Region ON staging.Orders (Region) INCLUDE (OrderStatus, OrderValue, DeliveryDays, IsDelayed);
GO
