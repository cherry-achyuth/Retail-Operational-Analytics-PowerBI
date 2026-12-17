# Power BI Dashboard Design Specification

The Power BI report (**Retail Operational Analytics**) consists of **three focused pages** designed for operations managers, logistics leads, and business stakeholders.

---

## Visual Theme & Layout Standards

- **Canvas Size**: `16:9` (1280 × 720 px)
- **Color Palette**:
  - Primary Navy: `#1E3A5F` (headers, primary bars)
  - Positive / On-Time Teal: `#1B8A6B`
  - Warning / Pending Amber: `#E69F00`
  - Exception / Cancelled / Delayed Coral Red: `#D55E00`
  - Neutral Card Background: `#F8FAFC` with subtle `#E2E8F0` border
- **Typography**: Segoe UI (Page title `18 pt Bold`, KPI values `26 pt Bold`, visual titles `12 pt SemiBold`, labels `10 pt`).

---

## Page 1: Executive Operations Overview

**Audience**: Operations Director & Store/Regional Managers  
**Purpose**: High-level snapshot of order volume, net sales, fulfilment completion, and regional revenue performance.

### Slicers (Top Bar)
1. **Date** (`DimDate[Date]` — Between / Relative Date slicer)
2. **Region** (`staging Stores[Region]` — Dropdown / Multi-select)
3. **Store** (`staging Stores[StoreName]` — Dropdown / Multi-select)

### KPI Cards (Top Row — 5 Cards)
1. **Total Orders** (`[Total Orders]`)
2. **Total Revenue** (`[Total Revenue]`)
3. **Delivered Orders** (`[Total Delivered Orders]`)
4. **Cancelled Orders** (`[Total Cancelled Orders]`)
5. **Delivery Success Rate** (`[Delivery Success Rate]`)

### Main Visuals (2 × 2 Grid)
1. **Monthly Order Trend** *(Line Chart)*
   - X-axis: `DimDate[YearMonthLabel]`
   - Y-axis: `[Total Orders]`
   - Secondary line / tooltip: `[Total Delivered Orders]`
2. **Monthly Revenue Trend** *(Area / Line Chart)*
   - X-axis: `DimDate[YearMonthLabel]`
   - Y-axis: `[Total Revenue]`
   - Tooltip: `[Average Order Value]`
3. **Order Status Distribution** *(Donut Chart)*
   - Legend: `'staging Orders'[OrderStatus]`
   - Values: `[Total Orders]`
   - Colors: Delivered = Teal, Cancelled = Coral Red, Pending/Processing = Amber, Shipped = Navy
4. **Regional Sales Comparison** *(Clustered Bar Chart)*
   - Y-axis: `'staging Stores'[Region]`
   - X-axis: `[Total Revenue]`
   - Data labels enabled; tooltip shows `[Total Orders]` and `[Delivery Success Rate]`

---

## Page 2: Delivery Performance

**Audience**: Logistics & Fulfilment Operations Team  
**Purpose**: Monitor carrier SLA compliance (5-day target), regional delivery speed, and open pre-shipment backlog.

### Slicers (Top Bar)
1. **Date** (`DimDate[Date]`)
2. **Region** (`staging Stores[Region]`)
3. **Order Status** (`'staging Orders'[OrderStatus]`)

### KPI Cards (Top Row — 4 Cards)
1. **Average Delivery Time** (`[Average Delivery Time]` — formatted as `3.85 Days`)
2. **On-Time Delivery Rate** (`[On-Time Delivery Rate]`)
3. **Delayed Orders** (`[Delayed Orders]`)
4. **Pending Orders** (`[Pending Orders]`)

### Main Visuals (2 × 2 Grid)
1. **Delivery Performance by Region** *(Clustered Column & Line Combo Chart)*
   - X-axis: `'staging Stores'[Region]`
   - Column Y-axis: `[On-Time Delivery Rate]`
   - Line Y-axis: `[Average Delivery Time]`
   - Constant SLA reference line at `5.0 Days`
2. **Monthly Delivery Trend** *(Line Chart)*
   - X-axis: `DimDate[YearMonthLabel]`
   - Y-axis: `[Average Delivery Time]`
   - Secondary Y-axis or companion chart: `[On-Time Delivery Rate]`
3. **Delayed Orders by Region** *(Horizontal Bar Chart)*
   - Y-axis: `'staging Stores'[Region]`
   - X-axis: `[Delayed Orders]`
   - Highlights `East` and `North` as primary delay hotspots
4. **Delivery Status Distribution** *(Stacked Bar / Donut Chart)*
   - Legend: `'staging Orders'[DeliverySLAStatus]` (`On Time`, `Delayed`, `Not Delivered`)
   - Values: `[Total Orders]`

---

## Page 3: Operational Exceptions

**Audience**: Exception Handling & Customer Operations Analysts  
**Purpose**: Surface individual problem orders (delayed deliveries, aged pending orders, overdue in-transit shipments, and cancellations) for immediate operational action.

### Slicers (Top Bar)
1. **Region** (`'reporting vw_OperationalExceptions'[Region]`)
2. **Exception Type** (`'reporting vw_OperationalExceptions'[ExceptionType]`)
3. **Severity** (`'reporting vw_OperationalExceptions'[ExceptionSeverity]`)

### Main Visuals
1. **Exception Counts by Region & Type** *(Stacked Bar Chart)*
   - Y-axis: `'reporting vw_OperationalExceptions'[Region]`
   - Legend: `ExceptionType` (`Delayed Delivery`, `Aged Pending Order`, `Overdue In-Transit`, `Cancelled Order`)
   - X-axis: `[Total Operational Exceptions]`
2. **Products with High Cancellation Rates** *(Clustered Bar Chart / Top N Table)*
   - Dimension: `'staging Products'[ProductName]` & `Category`
   - Values: `[Cancellation Rate]`, `[Total Cancelled Orders]`
   - Filter: `Top 10` by `[Cancellation Rate]` (with minimum order count filter, e.g., `Total Orders >= 20`)
3. **Cancelled Order Analysis by Region & Category** *(Matrix / Clustered Column)*
   - Tracks `[Total Cancelled Orders]` and `[Cancelled Order Value]` to show revenue at risk
4. **Delayed & Pending Order Summary Cards / Mini-Bars**
   - Breaks down `Aged Pending Order` (> 5 days open) vs. `Delayed Delivery` (> 5 days transit)
5. **Individual Exception Inspection Table** *(Full-Width Interactive Table Visual)*
   - Columns:
     - `OrderID`
     - `Region`
     - `StoreName`
     - `ProductName`
     - `OrderDate`
     - `PromisedDeliveryDate`
     - `OrderStatus`
     - `DeliveryDate`
     - `DeliveryDuration`
     - `ExceptionAgeDays`
     - `ExceptionType`
     - `ExceptionSeverity`
     - `OrderValue`
   - Conditional Formatting: Color-code `ExceptionSeverity` (`High` = Light Red fill, `Medium` = Light Amber fill) so analysts can export or act on critical orders immediately.
