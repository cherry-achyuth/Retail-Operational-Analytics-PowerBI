"""End-to-end Python ETL pipeline: Extract CSVs -> Transform/Validate -> Load to SQL Server."""

from __future__ import annotations

import logging
import sys
from pathlib import Path

import pandas as pd
from sqlalchemy import text
from sqlalchemy.engine import Engine
from sqlalchemy.exc import SQLAlchemyError

from src.config import (
    DATA_PROCESSED_DIR,
    DATA_RAW_DIR,
    DATABASE_DIR,
    DatabaseConfig,
    get_engine,
    setup_logging,
    test_connection,
)
from src.extract import extract_all
from src.transform import (
    transform_customers,
    transform_orders,
    transform_products,
    transform_stores,
)


def _split_sql_batches(sql_text: str) -> list[str]:
    """Split a T-SQL script on standalone GO batch separators."""
    batches: list[str] = []
    current: list[str] = []
    for line in sql_text.splitlines():
        if line.strip().upper() == "GO":
            batch = "\n".join(current).strip()
            if batch:
                batches.append(batch)
            current = []
        else:
            current.append(line)
    tail = "\n".join(current).strip()
    if tail:
        batches.append(tail)
    return batches


def ensure_database_and_schema(cfg: DatabaseConfig, logger: logging.Logger) -> None:
    """Create the target database, schemas, tables, and views if they do not exist."""
    master_engine = get_engine(cfg, database_override="master", autocommit=True)
    create_db_sql = (DATABASE_DIR / "01_create_database.sql").read_text(encoding="utf-8")
    with master_engine.connect() as conn:
        for batch in _split_sql_batches(create_db_sql):
            if batch.upper().startswith("USE "):
                continue
            conn.execute(text(batch))

    db_engine = get_engine(cfg, autocommit=True)
    with db_engine.connect() as conn:
        # Ensure schemas exist on target DB
        conn.execute(text("IF SCHEMA_ID('staging') IS NULL EXEC('CREATE SCHEMA staging');"))
        conn.execute(text("IF SCHEMA_ID('reporting') IS NULL EXEC('CREATE SCHEMA reporting');"))

        for script_name in ("02_create_tables.sql", "05_reporting_views.sql"):
            script_path = DATABASE_DIR / script_name
            sql_text = script_path.read_text(encoding="utf-8")
            for batch in _split_sql_batches(sql_text):
                if batch.upper().startswith("USE "):
                    continue
                conn.execute(text(batch))

    logger.info("Verified SQL Server database '%s', tables, and reporting views.", cfg.database)


def _to_sql_value(value: object) -> object:
    """Convert Pandas NA / NaN values to Python None for pyodbc parameterization."""
    if pd.isna(value):
        return None
    return value


def _load_new_rows(
    engine: Engine,
    table_name: str,
    pk_column: str,
    df: pd.DataFrame,
    columns: list[str],
    logger: logging.Logger,
) -> tuple[int, int]:
    """Insert only rows whose primary key is not already present in SQL Server.

    Uses parameterized INSERT statements via pyodbc executemany(fast_executemany=True)
    to prevent duplicate loading on reruns.
    """
    if df.empty:
        return 0, 0

    with engine.connect() as conn:
        existing_rows = conn.execute(text(f"SELECT {pk_column} FROM {table_name}")).fetchall()
    existing_ids = {str(row[0]) for row in existing_rows}

    new_df = df[~df[pk_column].astype(str).isin(existing_ids)].copy()
    skipped_count = len(df) - len(new_df)

    if new_df.empty:
        logger.info("%s: 0 inserted, %d skipped (already loaded).", table_name, skipped_count)
        return 0, skipped_count

    placeholders = ", ".join(["?"] * len(columns))
    col_list = ", ".join(columns)
    insert_sql = f"INSERT INTO {table_name} ({col_list}) VALUES ({placeholders})"

    records = [
        tuple(_to_sql_value(row[col]) for col in columns)
        for _, row in new_df[columns].iterrows()
    ]

    raw_conn = engine.raw_connection()
    try:
        cursor = raw_conn.cursor()
        cursor.fast_executemany = True
        cursor.executemany(insert_sql, records)
        raw_conn.commit()
    except Exception:
        raw_conn.rollback()
        raise
    finally:
        raw_conn.close()

    logger.info(
        "%s: %d inserted, %d skipped (already loaded).",
        table_name,
        len(records),
        skipped_count,
    )
    return len(records), skipped_count


def save_processed_outputs(
    stores_df: pd.DataFrame,
    customers_df: pd.DataFrame,
    products_df: pd.DataFrame,
    orders_valid_df: pd.DataFrame,
    orders_rejected_df: pd.DataFrame,
    processed_dir: Path | None = None,
) -> None:
    """Save cleaned and rejected datasets under data/processed/."""
    out_dir = processed_dir or DATA_PROCESSED_DIR
    out_dir.mkdir(parents=True, exist_ok=True)

    stores_df.to_csv(out_dir / "stores_cleaned.csv", index=False)
    customers_df.to_csv(out_dir / "customers_cleaned.csv", index=False)
    products_df.to_csv(out_dir / "products_cleaned.csv", index=False)
    orders_valid_df.to_csv(out_dir / "orders_cleaned.csv", index=False)
    orders_rejected_df.to_csv(out_dir / "rejected_orders.csv", index=False)


def run_pipeline(raw_dir: Path | None = None, processed_dir: Path | None = None) -> dict[str, int]:
    """Execute the full Extract-Transform-Load workflow."""
    logger = setup_logging()
    cfg = DatabaseConfig.from_env()

    logger.info("Starting Retail Operational Analytics ETL pipeline...")
    logger.info("Target SQL Server: server='%s', database='%s', auth='%s'", cfg.server, cfg.database, cfg.auth_type)

    try:
        ensure_database_and_schema(cfg, logger)
    except (SQLAlchemyError, ValueError) as exc:
        logger.error("Database initialization failed: %s", exc)
        raise

    ok, msg = test_connection(cfg)
    if not ok:
        logger.error(msg)
        raise ConnectionError(msg)
    logger.info(msg)

    # 1. Extract
    raw_datasets = extract_all(raw_dir=raw_dir, logger=logger)

    # 2. Transform & Validate
    stores_clean = transform_stores(raw_datasets["stores"])
    customers_clean = transform_customers(raw_datasets["customers"])
    products_clean = transform_products(raw_datasets["products"])
    orders_valid, orders_rejected = transform_orders(
        raw_datasets["orders"],
        valid_customer_ids=customers_clean["CustomerID"],
        valid_product_ids=products_clean["ProductID"],
        valid_store_ids=stores_clean["StoreID"],
    )

    logger.info(
        "Transformation summary -> Valid orders: %d | Rejected orders: %d",
        len(orders_valid),
        len(orders_rejected),
    )

    save_processed_outputs(
        stores_clean,
        customers_clean,
        products_clean,
        orders_valid,
        orders_rejected,
        processed_dir=processed_dir,
    )

    # 3. Load into SQL Server (parent tables first, then Orders)
    engine = get_engine(cfg)
    stores_ins, stores_skip = _load_new_rows(
        engine,
        "staging.Stores",
        "StoreID",
        stores_clean,
        ["StoreID", "StoreName", "StoreType", "City", "Region"],
        logger,
    )
    cust_ins, cust_skip = _load_new_rows(
        engine,
        "staging.Customers",
        "CustomerID",
        customers_clean,
        ["CustomerID", "CustomerName", "Email", "Segment", "City", "Region", "SignupDate"],
        logger,
    )
    prod_ins, prod_skip = _load_new_rows(
        engine,
        "staging.Products",
        "ProductID",
        products_clean,
        ["ProductID", "ProductName", "Category", "SubCategory", "UnitPrice", "IsActive"],
        logger,
    )
    ord_ins, ord_skip = _load_new_rows(
        engine,
        "staging.Orders",
        "OrderID",
        orders_valid,
        [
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
            "DeliveryDays",
            "OrderValue",
            "IsDelayed",
        ],
        logger,
    )

    summary = {
        "stores_inserted": stores_ins,
        "customers_inserted": cust_ins,
        "products_inserted": prod_ins,
        "orders_inserted": ord_ins,
        "orders_skipped_duplicate": ord_skip,
        "orders_rejected": len(orders_rejected),
    }

    logger.info(
        "Pipeline finished | Orders inserted: %d | Already in DB (skipped): %d | Rejected (saved to rejected_orders.csv): %d",
        ord_ins,
        ord_skip,
        len(orders_rejected),
    )
    return summary


if __name__ == "__main__":
    try:
        run_pipeline()
    except Exception as err:
        print(f"ERROR: Pipeline execution failed: {err}", file=sys.stderr)
        sys.exit(1)
