"""Configuration settings and SQL Server connection helpers."""

from __future__ import annotations

import logging
import os
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import quote_plus

from dotenv import load_dotenv
from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine
from sqlalchemy.exc import SQLAlchemyError

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DATA_RAW_DIR = PROJECT_ROOT / "data" / "raw"
DATA_PROCESSED_DIR = PROJECT_ROOT / "data" / "processed"
DATABASE_DIR = PROJECT_ROOT / "database"
LOGS_DIR = PROJECT_ROOT / "logs"

load_dotenv(PROJECT_ROOT / ".env")


@dataclass(frozen=True)
class DatabaseConfig:
    """SQL Server connection parameters loaded from environment variables."""

    server: str
    database: str
    auth_type: str
    username: str
    password: str
    driver: str
    trust_server_certificate: str

    @classmethod
    def from_env(cls) -> "DatabaseConfig":
        """Load database configuration from environment variables."""
        username = os.getenv("DB_USER", "").strip()
        password = os.getenv("DB_PASSWORD", "").strip()
        raw_auth = os.getenv("DB_AUTH_TYPE", "").strip().lower()

        if not raw_auth:
            # Default to Windows Authentication when placeholder or empty credentials are used
            raw_auth = "windows" if not username or username == "YOUR_USERNAME" else "sql"

        return cls(
            server=os.getenv("DB_SERVER", "localhost").strip(),
            database=os.getenv("DB_NAME", "RetailOperationalAnalytics").strip(),
            auth_type=raw_auth,
            username=username,
            password=password,
            driver=os.getenv("DB_DRIVER", "ODBC Driver 18 for SQL Server").strip(),
            trust_server_certificate=os.getenv("DB_TRUST_SERVER_CERTIFICATE", "yes").strip(),
        )

    def build_odbc_connection_string(self, database_override: str | None = None) -> str:
        """Build an ODBC connection string for pyodbc / SQLAlchemy."""
        target_db = database_override or self.database
        parts = [
            f"DRIVER={{{self.driver}}}",
            f"SERVER={self.server}",
            f"DATABASE={target_db}",
            f"TrustServerCertificate={self.trust_server_certificate}",
        ]
        if self.auth_type == "windows":
            parts.append("Trusted_Connection=yes")
        else:
            if not self.username or not self.password or self.username == "YOUR_USERNAME":
                raise ValueError(
                    "SQL Server Authentication selected, but DB_USER or DB_PASSWORD is missing. "
                    "Set valid credentials in .env or switch DB_AUTH_TYPE=windows."
                )
            parts.append(f"UID={self.username}")
            parts.append(f"PWD={self.password}")
        return ";".join(parts)

    def build_sqlalchemy_url(self, database_override: str | None = None) -> str:
        """Build a SQLAlchemy connection URL using odbc_connect."""
        odbc_str = self.build_odbc_connection_string(database_override=database_override)
        return f"mssql+pyodbc:///?odbc_connect={quote_plus(odbc_str)}"


def get_engine(
    config: DatabaseConfig | None = None,
    database_override: str | None = None,
    autocommit: bool = False,
) -> Engine:
    """Create a SQLAlchemy engine for SQL Server."""
    cfg = config or DatabaseConfig.from_env()
    url = cfg.build_sqlalchemy_url(database_override=database_override)
    isolation = "AUTOCOMMIT" if autocommit else None
    kwargs = {"fast_executemany": True}
    if isolation:
        kwargs["isolation_level"] = isolation
    return create_engine(url, **kwargs)


def test_connection(config: DatabaseConfig | None = None) -> tuple[bool, str]:
    """Test connectivity to SQL Server and return (success, message)."""
    cfg = config or DatabaseConfig.from_env()
    try:
        engine = get_engine(cfg)
        with engine.connect() as conn:
            row = conn.execute(
                text("SELECT @@SERVERNAME AS server_name, DB_NAME() AS db_name, SYSTEM_USER AS login_user")
            ).fetchone()
        return (
            True,
            f"Connected to SQL Server '{row.server_name}' database '{row.db_name}' as '{row.login_user}'.",
        )
    except (SQLAlchemyError, ValueError) as exc:
        return (
            False,
            f"SQL Server connection failed (server='{cfg.server}', db='{cfg.database}', "
            f"auth='{cfg.auth_type}'): {exc}",
        )


def setup_logging(log_filename: str = "pipeline.log") -> logging.Logger:
    """Configure console and file logging under logs/."""
    LOGS_DIR.mkdir(parents=True, exist_ok=True)
    logger = logging.getLogger("retail_analytics")
    if logger.handlers:
        return logger

    logger.setLevel(logging.INFO)
    formatter = logging.Formatter("%(asctime)s | %(levelname)-8s | %(message)s", "%Y-%m-%d %H:%M:%S")

    file_handler = logging.FileHandler(LOGS_DIR / log_filename, encoding="utf-8")
    file_handler.setFormatter(formatter)

    stream_handler = logging.StreamHandler()
    stream_handler.setFormatter(formatter)

    logger.addHandler(file_handler)
    logger.addHandler(stream_handler)
    return logger
