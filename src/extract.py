"""Extract raw CSV datasets and validate required schemas."""

from __future__ import annotations

import logging
from pathlib import Path

import pandas as pd

from src.config import DATA_RAW_DIR

REQUIRED_COLUMNS: dict[str, list[str]] = {
    "stores": ["StoreID", "StoreName", "StoreType", "City", "Region"],
    "customers": ["CustomerID", "CustomerName", "Email", "Segment", "City", "Region", "SignupDate"],
    "products": ["ProductID", "ProductName", "Category", "SubCategory", "UnitPrice", "IsActive"],
    "orders": [
        "OrderID",
        "CustomerID",
        "ProductID",
        "StoreID",
        "OrderDate",
        "PromisedDeliveryDate",
        "DeliveryDate",
        "OrderStatus",
        "Quantity",
        "UnitPrice",
        "Discount",
        "ShippingCost",
        "Region",
    ],
}

SOURCE_FILENAMES: dict[str, str] = {
    "stores": "Stores.csv",
    "customers": "Customers.csv",
    "products": "Products.csv",
    "orders": "Orders.csv",
}


def validate_columns(df: pd.DataFrame, required_cols: list[str], dataset_name: str) -> None:
    """Validate that all required columns exist in the DataFrame."""
    cleaned_cols = [str(col).strip() for col in df.columns]
    missing = [col for col in required_cols if col not in cleaned_cols]
    if missing:
        raise ValueError(
            f"Dataset '{dataset_name}' is missing required columns: {', '.join(missing)}"
        )


def read_csv_dataset(
    file_path: Path,
    dataset_name: str,
    logger: logging.Logger | None = None,
) -> pd.DataFrame:
    """Read a CSV file, validate required columns, and log record count."""
    if not file_path.exists():
        raise FileNotFoundError(f"Source file not found for '{dataset_name}': {file_path}")

    df = pd.read_csv(file_path, dtype=str, keep_default_na=True)
    df.columns = [str(col).strip() for col in df.columns]
    validate_columns(df, REQUIRED_COLUMNS[dataset_name], dataset_name)

    msg = f"Extracted {len(df):,} rows from {file_path.name}"
    if logger:
        logger.info(msg)
    else:
        print(msg)
    return df


def extract_all(
    raw_dir: Path | None = None,
    logger: logging.Logger | None = None,
) -> dict[str, pd.DataFrame]:
    """Extract all four retail CSV datasets from the raw data directory."""
    source_dir = raw_dir or DATA_RAW_DIR
    datasets: dict[str, pd.DataFrame] = {}

    for key, filename in SOURCE_FILENAMES.items():
        datasets[key] = read_csv_dataset(source_dir / filename, key, logger=logger)

    return datasets
