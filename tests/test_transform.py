"""Unit tests for data extraction validation and transformation logic."""

from __future__ import annotations

import pandas as pd
import pytest

from src.extract import validate_columns
from src.transform import standardize_order_status, transform_orders


def _sample_orders_df(rows: list[dict]) -> pd.DataFrame:
    return pd.DataFrame(rows)


def test_validate_columns_raises_on_missing_column() -> None:
    df = pd.DataFrame({"OrderID": ["ORD001"], "CustomerID": ["CUST001"]})
    with pytest.raises(ValueError, match="missing required columns"):
        validate_columns(df, ["OrderID", "CustomerID", "OrderDate"], "orders")


def test_standardize_order_status_normalizes_casing_and_spaces() -> None:
    raw = pd.Series([" delivered ", "CANCELLED", "pending", "In Transit", "processing"])
    result = standardize_order_status(raw).tolist()
    assert result == ["Delivered", "Cancelled", "Pending", "Shipped", "Processing"]


def test_transform_orders_calculates_derived_fields_and_skips_delivery_days_for_non_delivered() -> None:
    df = _sample_orders_df(
        [
            {
                "OrderID": "ORD001",
                "CustomerID": "CUST0001",
                "ProductID": "PROD001",
                "StoreID": "STR01",
                "OrderDate": "2026-05-01",
                "PromisedDeliveryDate": "2026-05-06",
                "DeliveryDate": "2026-05-04",
                "OrderStatus": " delivered ",
                "Quantity": 2,
                "UnitPrice": 50.0,
                "Discount": 10.0,
                "ShippingCost": 5.0,
                "Region": "North",
            },
            {
                "OrderID": "ORD002",
                "CustomerID": "CUST0001",
                "ProductID": "PROD001",
                "StoreID": "STR01",
                "OrderDate": "2026-05-01",
                "PromisedDeliveryDate": "2026-05-06",
                "DeliveryDate": "2026-05-09",
                "OrderStatus": "Delivered",
                "Quantity": 1,
                "UnitPrice": 100.0,
                "Discount": 0.0,
                "ShippingCost": 6.0,
                "Region": "East",
            },
            {
                "OrderID": "ORD003",
                "CustomerID": "CUST0002",
                "ProductID": "PROD002",
                "StoreID": "STR02",
                "OrderDate": "2026-05-02",
                "PromisedDeliveryDate": "2026-05-07",
                "DeliveryDate": "",
                "OrderStatus": "PENDING",
                "Quantity": 3,
                "UnitPrice": 30.0,
                "Discount": 5.0,
                "ShippingCost": 4.0,
                "Region": "South",
            },
            {
                "OrderID": "ORD004",
                "CustomerID": "CUST0003",
                "ProductID": "PROD003",
                "StoreID": "STR03",
                "OrderDate": "2026-05-02",
                "PromisedDeliveryDate": "2026-05-07",
                "DeliveryDate": "",
                "OrderStatus": "cancelled",
                "Quantity": 1,
                "UnitPrice": 40.0,
                "Discount": 0.0,
                "ShippingCost": 0.0,
                "Region": "West",
            },
        ]
    )

    valid_df, rejected_df = transform_orders(
        df,
        valid_customer_ids={"CUST0001", "CUST0002", "CUST0003"},
        valid_product_ids={"PROD001", "PROD002", "PROD003"},
        valid_store_ids={"STR01", "STR02", "STR03"},
    )

    assert len(rejected_df) == 0
    assert len(valid_df) == 4

    # On-time delivered order
    row1 = valid_df.loc[valid_df["OrderID"] == "ORD001"].iloc[0]
    assert row1["OrderStatus"] == "Delivered"
    assert row1["OrderValue"] == 90.0
    assert row1["DeliveryDays"] == 3
    assert row1["IsDelayed"] == 0

    # Delayed delivered order
    row2 = valid_df.loc[valid_df["OrderID"] == "ORD002"].iloc[0]
    assert row2["DeliveryDays"] == 8
    assert row2["IsDelayed"] == 1

    # Pending & Cancelled orders must NOT compute DeliveryDays or IsDelayed
    row3 = valid_df.loc[valid_df["OrderID"] == "ORD003"].iloc[0]
    assert row3["OrderStatus"] == "Pending"
    assert row3["OrderValue"] == 85.0
    assert pd.isna(row3["DeliveryDays"])
    assert pd.isna(row3["IsDelayed"])

    row4 = valid_df.loc[valid_df["OrderID"] == "ORD004"].iloc[0]
    assert row4["OrderStatus"] == "Cancelled"
    assert pd.isna(row4["DeliveryDays"])
    assert pd.isna(row4["IsDelayed"])


def test_transform_orders_quarantines_invalid_records_with_reasons() -> None:
    df = _sample_orders_df(
        [
            # Valid
            {
                "OrderID": "ORD100",
                "CustomerID": "CUST0001",
                "ProductID": "PROD001",
                "StoreID": "STR01",
                "OrderDate": "2026-06-01",
                "PromisedDeliveryDate": "2026-06-06",
                "DeliveryDate": "2026-06-04",
                "OrderStatus": "Delivered",
                "Quantity": 1,
                "UnitPrice": 50.0,
                "Discount": 0.0,
                "ShippingCost": 5.0,
                "Region": "North",
            },
            # Invalid: DeliveryDate earlier than OrderDate
            {
                "OrderID": "ORD101",
                "CustomerID": "CUST0001",
                "ProductID": "PROD001",
                "StoreID": "STR01",
                "OrderDate": "2026-06-10",
                "PromisedDeliveryDate": "2026-06-15",
                "DeliveryDate": "2026-06-08",
                "OrderStatus": "Delivered",
                "Quantity": 1,
                "UnitPrice": 50.0,
                "Discount": 0.0,
                "ShippingCost": 5.0,
                "Region": "North",
            },
            # Invalid: Quantity <= 0 and unknown CustomerID
            {
                "OrderID": "ORD102",
                "CustomerID": "CUST9999",
                "ProductID": "PROD001",
                "StoreID": "STR01",
                "OrderDate": "2026-06-10",
                "PromisedDeliveryDate": "2026-06-15",
                "DeliveryDate": "",
                "OrderStatus": "Pending",
                "Quantity": 0,
                "UnitPrice": 50.0,
                "Discount": 0.0,
                "ShippingCost": 5.0,
                "Region": "North",
            },
            # Invalid: Duplicate OrderID
            {
                "OrderID": "ORD100",
                "CustomerID": "CUST0001",
                "ProductID": "PROD001",
                "StoreID": "STR01",
                "OrderDate": "2026-06-01",
                "PromisedDeliveryDate": "2026-06-06",
                "DeliveryDate": "2026-06-04",
                "OrderStatus": "Delivered",
                "Quantity": 1,
                "UnitPrice": 50.0,
                "Discount": 0.0,
                "ShippingCost": 5.0,
                "Region": "North",
            },
        ]
    )

    valid_df, rejected_df = transform_orders(
        df,
        valid_customer_ids={"CUST0001"},
        valid_product_ids={"PROD001"},
        valid_store_ids={"STR01"},
    )

    assert len(valid_df) == 1
    assert len(rejected_df) == 3

    reasons_by_id = rejected_df.set_index("OrderID")["RejectionReason"].to_dict()
    assert "DeliveryDate earlier than OrderDate" in reasons_by_id["ORD101"]
    assert "Unknown CustomerID" in reasons_by_id["ORD102"]
    assert "Quantity must be > 0" in reasons_by_id["ORD102"]
    assert "Duplicate OrderID" in reasons_by_id["ORD100"]
