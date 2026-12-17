"""Transform and validate retail operational datasets using Pandas."""

from __future__ import annotations

from typing import Iterable

import pandas as pd

ALLOWED_STATUSES = ("Pending", "Processing", "Shipped", "Delivered", "Cancelled")
STATUS_MAP = {
    "pending": "Pending",
    "processing": "Processing",
    "in process": "Processing",
    "shipped": "Shipped",
    "in transit": "Shipped",
    "delivered": "Delivered",
    "completed": "Delivered",
    "cancelled": "Cancelled",
    "canceled": "Cancelled",
}


def clean_column_names(df: pd.DataFrame) -> pd.DataFrame:
    """Return a copy with whitespace-trimmed column names."""
    cleaned = df.copy()
    cleaned.columns = [str(col).strip() for col in cleaned.columns]
    return cleaned


def standardize_order_status(series: pd.Series) -> pd.Series:
    """Normalize OrderStatus casing and known synonyms."""
    normalized = series.fillna("").astype(str).str.strip().str.lower()
    return normalized.map(STATUS_MAP).fillna(series.fillna("").astype(str).str.strip().str.title())


def transform_stores(df: pd.DataFrame) -> pd.DataFrame:
    """Clean Stores master data."""
    stores = clean_column_names(df)
    for col in ["StoreID", "StoreName", "StoreType", "City", "Region"]:
        stores[col] = stores[col].fillna("").astype(str).str.strip()
    stores = stores[stores["StoreID"] != ""].drop_duplicates(subset=["StoreID"], keep="first")
    return stores.reset_index(drop=True)


def transform_customers(df: pd.DataFrame) -> pd.DataFrame:
    """Clean Customers master data."""
    customers = clean_column_names(df)
    for col in ["CustomerID", "CustomerName", "Email", "Segment", "City", "Region"]:
        customers[col] = customers[col].fillna("").astype(str).str.strip()
    customers["SignupDate"] = pd.to_datetime(customers["SignupDate"], errors="coerce").dt.date
    customers = customers[customers["CustomerID"] != ""].drop_duplicates(
        subset=["CustomerID"], keep="first"
    )
    return customers.reset_index(drop=True)


def transform_products(df: pd.DataFrame) -> pd.DataFrame:
    """Clean Products master data."""
    products = clean_column_names(df)
    for col in ["ProductID", "ProductName", "Category", "SubCategory"]:
        products[col] = products[col].fillna("").astype(str).str.strip()
    products["UnitPrice"] = pd.to_numeric(products["UnitPrice"], errors="coerce").round(2)
    products["IsActive"] = (
        pd.to_numeric(products["IsActive"], errors="coerce").fillna(1).astype(int).clip(0, 1)
    )
    products = products[
        (products["ProductID"] != "") & products["UnitPrice"].notna() & (products["UnitPrice"] >= 0)
    ].drop_duplicates(subset=["ProductID"], keep="first")
    return products.reset_index(drop=True)


def _collect_rejection_reasons(
    orders: pd.DataFrame,
    valid_customer_ids: set[str] | None = None,
    valid_product_ids: set[str] | None = None,
    valid_store_ids: set[str] | None = None,
) -> pd.Series:
    """Evaluate row-level validation rules and return semicolon-separated reasons."""
    reasons = pd.Series([""] * len(orders), index=orders.index, dtype=object)

    def add_reason(mask: pd.Series, message: str) -> None:
        nonlocal reasons
        mask_bool = mask.fillna(False)
        reasons = reasons.where(
            ~mask_bool,
            reasons.where(reasons == "", reasons + "; ") + message,
        )

    add_reason(orders["OrderID"] == "", "Missing OrderID")
    add_reason(orders["OrderID"].duplicated(keep="first") & (orders["OrderID"] != ""), "Duplicate OrderID")
    add_reason(orders["CustomerID"] == "", "Missing CustomerID")
    add_reason(orders["ProductID"] == "", "Missing ProductID")
    add_reason(orders["StoreID"] == "", "Missing StoreID")

    if valid_customer_ids is not None:
        add_reason(~orders["CustomerID"].isin(valid_customer_ids), "Unknown CustomerID")
    if valid_product_ids is not None:
        add_reason(~orders["ProductID"].isin(valid_product_ids), "Unknown ProductID")
    if valid_store_ids is not None:
        add_reason(~orders["StoreID"].isin(valid_store_ids), "Unknown StoreID")

    add_reason(orders["OrderDate"].isna(), "Invalid or missing OrderDate")
    add_reason(orders["PromisedDeliveryDate"].isna(), "Invalid or missing PromisedDeliveryDate")
    add_reason(~orders["OrderStatus"].isin(ALLOWED_STATUSES), "Invalid OrderStatus")

    add_reason(orders["Quantity"].isna() | (orders["Quantity"] <= 0), "Quantity must be > 0")
    add_reason(orders["UnitPrice"].isna() | (orders["UnitPrice"] < 0), "UnitPrice must be >= 0")
    add_reason(orders["Discount"].isna() | (orders["Discount"] < 0), "Discount must be >= 0")
    add_reason(orders["ShippingCost"].isna() | (orders["ShippingCost"] < 0), "ShippingCost must be >= 0")

    gross = orders["Quantity"] * orders["UnitPrice"]
    add_reason(orders["Discount"] > gross, "Discount exceeds gross order amount")

    delivered_mask = orders["OrderStatus"] == "Delivered"
    add_reason(delivered_mask & orders["DeliveryDate"].isna(), "Delivered order missing DeliveryDate")
    add_reason(
        (~delivered_mask) & orders["DeliveryDate"].notna(),
        "Non-delivered order has DeliveryDate",
    )
    add_reason(
        orders["DeliveryDate"].notna()
        & orders["OrderDate"].notna()
        & (orders["DeliveryDate"] < orders["OrderDate"]),
        "DeliveryDate earlier than OrderDate",
    )

    return reasons


def transform_orders(
    df: pd.DataFrame,
    valid_customer_ids: Iterable[str] | None = None,
    valid_product_ids: Iterable[str] | None = None,
    valid_store_ids: Iterable[str] | None = None,
) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Clean, validate, and enrich orders.

    Returns:
        (valid_orders_df, rejected_orders_df) — invalid rows are quarantined
        with a RejectionReason column rather than silently dropped.
    """
    orders = clean_column_names(df)

    for col in ["OrderID", "CustomerID", "ProductID", "StoreID", "Region"]:
        orders[col] = orders[col].fillna("").astype(str).str.strip()

    orders["OrderStatus"] = standardize_order_status(orders["OrderStatus"])

    # Parse date columns
    for date_col in ["OrderDate", "PromisedDeliveryDate", "DeliveryDate"]:
        orders[date_col] = pd.to_datetime(orders[date_col], errors="coerce")

    # Parse numeric columns and fill missing optional costs safely
    orders["Quantity"] = pd.to_numeric(orders["Quantity"], errors="coerce")
    orders["UnitPrice"] = pd.to_numeric(orders["UnitPrice"], errors="coerce").round(2)
    orders["Discount"] = pd.to_numeric(orders["Discount"], errors="coerce").fillna(0.0).round(2)
    orders["ShippingCost"] = (
        pd.to_numeric(orders["ShippingCost"], errors="coerce").fillna(0.0).round(2)
    )

    cust_set = set(valid_customer_ids) if valid_customer_ids is not None else None
    prod_set = set(valid_product_ids) if valid_product_ids is not None else None
    store_set = set(valid_store_ids) if valid_store_ids is not None else None

    rejection_reasons = _collect_rejection_reasons(
        orders,
        valid_customer_ids=cust_set,
        valid_product_ids=prod_set,
        valid_store_ids=store_set,
    )

    invalid_mask = rejection_reasons != ""
    rejected_df = orders.loc[invalid_mask].copy()
    rejected_df["RejectionReason"] = rejection_reasons.loc[invalid_mask]

    valid_df = orders.loc[~invalid_mask].copy()
    valid_df["Quantity"] = valid_df["Quantity"].astype(int)

    # Derived metric 1: Order Value = Quantity * UnitPrice - Discount
    valid_df["OrderValue"] = (
        valid_df["Quantity"] * valid_df["UnitPrice"] - valid_df["Discount"]
    ).round(2)

    # Derived metric 2: Delivery Days = DeliveryDate - OrderDate (ONLY for Delivered orders)
    delivered_mask = valid_df["OrderStatus"] == "Delivered"
    valid_df["DeliveryDays"] = pd.Series([pd.NA] * len(valid_df), index=valid_df.index, dtype="Int64")
    valid_df.loc[delivered_mask, "DeliveryDays"] = (
        valid_df.loc[delivered_mask, "DeliveryDate"] - valid_df.loc[delivered_mask, "OrderDate"]
    ).dt.days.astype("Int64")

    # Derived metric 3: IsDelayed (1 = delivered after PromisedDeliveryDate, 0 = on-time, NA = not delivered)
    valid_df["IsDelayed"] = pd.Series([pd.NA] * len(valid_df), index=valid_df.index, dtype="Int64")
    valid_df.loc[delivered_mask, "IsDelayed"] = (
        valid_df.loc[delivered_mask, "DeliveryDate"]
        > valid_df.loc[delivered_mask, "PromisedDeliveryDate"]
    ).astype("Int64")

    # Convert timestamps to python date objects for clean CSV/SQL serialization
    for date_col in ["OrderDate", "PromisedDeliveryDate", "DeliveryDate"]:
        valid_df[date_col] = valid_df[date_col].dt.date

    return valid_df.reset_index(drop=True), rejected_df.reset_index(drop=True)
