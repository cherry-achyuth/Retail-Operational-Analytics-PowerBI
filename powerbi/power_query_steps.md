# Power Query Transformation & Connection Guide

This document details how to connect Power BI Desktop to the SQL Server `RetailOperationalAnalytics` database and prepare the model cleanly using Power Query.

---

## Step 1: Connect Power BI Desktop to SQL Server

1. Open **Power BI Desktop**.
2. Click **Get Data -> SQL Server**.
3. Enter connection details:
   - **Server**: `localhost` (or your named instance, e.g., `DESKTOP-QOI577O`)
   - **Database**: `RetailOperationalAnalytics`
   - **Data Connectivity mode**: **Import** *(recommended for best DAX performance and scheduled refreshes)*
4. When prompted for credentials:
   - Choose **Windows** -> **Use my current credentials** (for Windows Authentication), or
   - Choose **Database** and enter your SQL Server login if using SQL Server Authentication.
5. Click **OK**. If a certificate encryption warning appears for `localhost`, click **OK** to connect using standard local trust.

---

## Step 2: Select Tables and Views in Navigator

Select the following tables and views in the Navigator window, then click **Transform Data** to open Power Query Editor:

- `staging.Orders`
- `staging.Customers`
- `staging.Products`
- `staging.Stores`
- `reporting.vw_OperationalExceptions` *(powers the detailed exception drill-down table on Page 3)*

---

## Step 3: Power Query Cleaning & Verification Steps

Even though `src/transform.py` has already validated and cleaned the data before loading SQL Server, apply and verify these Power Query steps for good BI modeling hygiene:

### 1. `staging Orders`
- **Verify Data Types**:
  - `OrderID`, `CustomerID`, `ProductID`, `StoreID`, `OrderStatus`, `Region` -> `Text`
  - `OrderDate`, `PromisedDeliveryDate`, `DeliveryDate` -> `Date`
  - `Quantity`, `DeliveryDays` -> `Whole Number` (`Int64.Type`)
  - `UnitPrice`, `Discount`, `ShippingCost`, `OrderValue` -> `Decimal Number` or `Fixed Decimal Number`
  - `IsDelayed` -> `Whole Number` (`0`, `1`, or `null` — keep as Whole Number or Nullable Integer rather than replacing `null` with `0` so non-delivered orders are never miscounted as on-time)
- **Remove Internal ETL Metadata**:
  - Right-click `LoadedAt` -> **Remove** (not needed in the semantic model).
- **Add Helper Column (Optional in Power Query)**:
  - Add `DeliveryStatusLabel`:
    ```powerquery
    Table.AddColumn(
        #"Removed Columns",
        "DeliverySLAStatus",
        each if [OrderStatus] <> "Delivered" then "Not Delivered"
             else if [IsDelayed] = 1 then "Delayed"
             else "On Time",
        type text
    )
    ```

### 2. `staging Customers`, `staging Products`, `staging Stores`
- Confirm primary keys (`CustomerID`, `ProductID`, `StoreID`) have `Text` type and zero nulls.
- In `staging Products`, verify `UnitPrice` is `Decimal Number` and `IsActive` is `True/False` or `Whole Number`.
- In `staging Stores` and `staging Customers`, verify `Region` has consistent title-case text (`North`, `South`, `East`, `West`, `Central`).

### 3. `reporting vw_OperationalExceptions`
- Verify `OrderDate`, `PromisedDeliveryDate`, and `DeliveryDate` are `Date`.
- Verify `DeliveryDuration` and `ExceptionAgeDays` are `Whole Number`.
- Verify `OrderValue` is `Fixed Decimal Number`.
- Keep `ExceptionType` (`Delayed Delivery`, `Aged Pending Order`, `Overdue In-Transit`, `Cancelled Order`) and `ExceptionSeverity` (`High`, `Medium`) as `Text`.

---

## Step 4: Close & Apply and Configure Relationships

Click **Close & Apply**, then open the **Model** view in Power BI Desktop and configure these single-direction (`1:*`) relationships:

| From (One Side) | To (Many Side) | Cardinality | Cross-Filter Direction |
|---|---|---|---|
| `DimDate[Date]` | `staging Orders[OrderDate]` | `1 : *` | Single |
| `staging Customers[CustomerID]` | `staging Orders[CustomerID]` | `1 : *` | Single |
| `staging Products[ProductID]` | `staging Orders[ProductID]` | `1 : *` | Single |
| `staging Stores[StoreID]` | `staging Orders[StoreID]` | `1 : *` | Single |

> **Note on `reporting vw_OperationalExceptions`**: Keep `reporting vw_OperationalExceptions` connected to `DimDate[Date]` (`1 : *` on `OrderDate`) and `staging Stores[StoreID]` (`1 : *`), or use it as a dedicated exception reporting table on Page 3 with its own Region/Status slicers so filters never conflict with `staging Orders`.
