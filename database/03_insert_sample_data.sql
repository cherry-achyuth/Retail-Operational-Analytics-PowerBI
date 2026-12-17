-- ============================================================================
-- 03_insert_sample_data.sql
-- Purpose: Insert a small, idempotent sample dataset for manual SSMS testing.
-- Note:    The full 10,000-order dataset is loaded by running:
--          python -m src.pipeline
-- ============================================================================

USE RetailOperationalAnalytics;
GO

-- Sample Stores
IF NOT EXISTS (SELECT 1 FROM staging.Stores WHERE StoreID = 'STR01')
BEGIN
    INSERT INTO staging.Stores (StoreID, StoreName, StoreType, City, Region)
    VALUES
        ('STR01', 'North Hub Flagship',   'Flagship',        'Delhi',     'North'),
        ('STR02', 'South Metro Center',   'Regional Center', 'Bengaluru', 'South'),
        ('STR03', 'East Express Depot',   'Warehouse Hub',   'Kolkata',   'East'),
        ('STR04', 'West Coast Flagship',  'Flagship',        'Mumbai',    'West'),
        ('STR05', 'Central City Store',   'City Express',    'Indore',    'Central');
END;
GO

-- Sample Customers
IF NOT EXISTS (SELECT 1 FROM staging.Customers WHERE CustomerID = 'CUST0001')
BEGIN
    INSERT INTO staging.Customers (CustomerID, CustomerName, Email, Segment, City, Region, SignupDate)
    VALUES
        ('CUST0001', 'Aarav Sharma',  'aarav.sharma1@example.com',  'Consumer',       'Delhi',     'North',   '2024-02-15'),
        ('CUST0002', 'Diya Patel',    'diya.patel2@example.com',    'Corporate',      'Mumbai',    'West',    '2024-04-20'),
        ('CUST0003', 'Rohan Reddy',   'rohan.reddy3@example.com',   'Small Business', 'Bengaluru', 'South',   '2024-06-11'),
        ('CUST0004', 'Ananya Das',    'ananya.das4@example.com',    'Consumer',       'Kolkata',   'East',    '2024-08-05'),
        ('CUST0005', 'Vikram Joshi',  'vikram.joshi5@example.com',  'Corporate',      'Indore',    'Central', '2024-10-18');
END;
GO

-- Sample Products
IF NOT EXISTS (SELECT 1 FROM staging.Products WHERE ProductID = 'PROD001')
BEGIN
    INSERT INTO staging.Products (ProductID, ProductName, Category, SubCategory, UnitPrice, IsActive)
    VALUES
        ('PROD001', 'Wireless Earbuds',     'Electronics',      'Audio',      129.99, 1),
        ('PROD002', 'Electric Kettle',      'Home & Kitchen',   'Appliances',  49.50, 1),
        ('PROD003', 'Cotton Polo Shirt',    'Apparel',          'Casual',      35.00, 1),
        ('PROD004', 'Ergonomic Laptop Stand','Office Supplies', 'Ergonomics',  64.00, 1),
        ('PROD005', 'Yoga Mat 6mm',         'Sports & Fitness', 'Yoga',        29.99, 1);
END;
GO

-- Sample Orders (only inserted if Orders table is empty so full pipeline loads are unaffected)
IF NOT EXISTS (SELECT 1 FROM staging.Orders)
BEGIN
    INSERT INTO staging.Orders (
        OrderID, CustomerID, ProductID, StoreID, OrderDate, PromisedDeliveryDate,
        DeliveryDate, OrderStatus, Quantity, UnitPrice, Discount, ShippingCost,
        Region, DeliveryDays, OrderValue, IsDelayed
    )
    VALUES
        ('ORD00001', 'CUST0001', 'PROD001', 'STR01', '2026-11-01', '2026-11-06', '2026-11-04', 'Delivered',  1, 129.99, 10.00, 6.50, 'North',   3, 119.99, 0),
        ('ORD00002', 'CUST0002', 'PROD002', 'STR04', '2026-11-02', '2026-11-07', '2026-11-05', 'Delivered',  2,  49.50,  0.00, 5.00, 'West',    3,  99.00, 0),
        ('ORD00003', 'CUST0004', 'PROD003', 'STR03', '2026-11-03', '2026-11-08', '2026-11-11', 'Delivered',  3,  35.00,  5.25, 7.50, 'East',    8,  99.75, 1),
        ('ORD00004', 'CUST0003', 'PROD004', 'STR02', '2026-11-10', '2026-11-15', NULL,         'Cancelled',  1,  64.00,  0.00, 0.00, 'South',   NULL, 64.00, NULL),
        ('ORD00005', 'CUST0005', 'PROD005', 'STR05', '2026-12-01', '2026-12-06', NULL,         'Pending',    2,  29.99,  0.00, 4.50, 'Central', NULL, 59.98, NULL);
END;
GO
