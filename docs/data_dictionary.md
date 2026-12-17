# Data Dictionary

## Dataset Provenance

All data in `data/raw/` is **100% synthetic**, generated deterministically via `src/generate_data.py` using fixed random seed `42` for full reproducibility in interviews and portfolio demos.

---

## 1. `staging.Orders` (Source: `data/raw/Orders.csv`)

| Column | SQL Data Type | Nullable | Description & Business Rule |
|---|---|---|---|
| `OrderID` | `VARCHAR(20)` | No (PK) | Unique order identifier (e.g., `ORD00001`). |
| `CustomerID` | `VARCHAR(20)` | No (FK) | References `staging.Customers(CustomerID)`. |
| `ProductID` | `VARCHAR(20)` | No (FK) | References `staging.Products(ProductID)`. |
| `StoreID` | `VARCHAR(20)` | No (FK) | References `staging.Stores(StoreID)`. |
| `OrderDate` | `DATE` | No | Date the customer placed the order. |
| `PromisedDeliveryDate` | `DATE` | No | Target delivery date (`OrderDate + 5 calendar days` SLA). |
| `DeliveryDate` | `DATE` | Yes | Actual delivery date; `NULL` when `OrderStatus <> 'Delivered'`. |
| `OrderStatus` | `VARCHAR(20)` | No | Canonical status: `Pending`, `Processing`, `Shipped`, `Delivered`, or `Cancelled`. |
| `Quantity` | `INT` | No | Units ordered (`> 0`). |
| `UnitPrice` | `DECIMAL(10,2)` | No | Unit selling price at order time (`>= 0`). |
| `Discount` | `DECIMAL(10,2)` | No | Total line discount applied (`>= 0` and `<= Quantity * UnitPrice`). |
| `ShippingCost` | `DECIMAL(10,2)` | No | Shipping fee associated with the order (`>= 0`). |
| `Region` | `VARCHAR(50)` | No | Sales/fulfilment region (`North`, `South`, `East`, `West`, `Central`). |
| `DeliveryDays` | `INT` | Yes | Derived: `DeliveryDate - OrderDate` (populated **only** for `Delivered` orders). |
| `OrderValue` | `DECIMAL(12,2)` | No | Derived: `(Quantity * UnitPrice) - Discount`. |
| `IsDelayed` | `BIT` | Yes | Derived: `1` if `DeliveryDate > PromisedDeliveryDate`, `0` if on time, `NULL` if not delivered. |
| `LoadedAt` | `DATETIME2` | No | UTC timestamp when the ETL pipeline inserted the row. |

---

## 2. `staging.Customers` (Source: `data/raw/Customers.csv`)

| Column | SQL Data Type | Nullable | Description |
|---|---|---|---|
| `CustomerID` | `VARCHAR(20)` | No (PK) | Unique customer identifier (`CUST0001`–`CUST0500`). |
| `CustomerName` | `VARCHAR(100)` | No | Customer full name. |
| `Email` | `VARCHAR(150)` | Yes | Synthetic contact email address. |
| `Segment` | `VARCHAR(50)` | No | Customer segment (`Consumer`, `Corporate`, `Small Business`). |
| `City` | `VARCHAR(50)` | No | Customer city. |
| `Region` | `VARCHAR(50)` | No | Customer geographic region. |
| `SignupDate` | `DATE` | Yes | Date customer registered. |

---

## 3. `staging.Products` (Source: `data/raw/Products.csv`)

| Column | SQL Data Type | Nullable | Description |
|---|---|---|---|
| `ProductID` | `VARCHAR(20)` | No (PK) | Unique product identifier (`PROD001`–`PROD050`). |
| `ProductName` | `VARCHAR(150)` | No | Catalog product name. |
| `Category` | `VARCHAR(60)` | No | Product category (`Electronics`, `Home & Kitchen`, `Apparel`, `Office Supplies`, `Sports & Fitness`). |
| `SubCategory` | `VARCHAR(60)` | No | Product sub-category. |
| `UnitPrice` | `DECIMAL(10,2)` | No | Standard catalog price (`>= 0`). |
| `IsActive` | `BIT` | No | Active catalog flag (`1` = active). |

---

## 4. `staging.Stores` (Source: `data/raw/Stores.csv`)

| Column | SQL Data Type | Nullable | Description |
|---|---|---|---|
| `StoreID` | `VARCHAR(20)` | No (PK) | Unique store identifier (`STR01`–`STR05`). |
| `StoreName` | `VARCHAR(100)` | No | Store / fulfilment hub name. |
| `StoreType` | `VARCHAR(50)` | No | Format (`Flagship`, `Regional Center`, `Warehouse Hub`, `City Express`). |
| `City` | `VARCHAR(50)` | No | Store city. |
| `Region` | `VARCHAR(50)` | No | Store operating region. |

---

## 5. `data/processed/rejected_orders.csv` (Quarantine Output)

Contains any raw rows from `Orders.csv` failing validation (e.g., negative quantity, `DeliveryDate < OrderDate`, missing `DeliveryDate` on a `Delivered` order, duplicate `OrderID`, unknown foreign keys) along with an explicit `RejectionReason` column.
