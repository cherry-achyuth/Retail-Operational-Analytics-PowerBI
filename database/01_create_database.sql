-- ============================================================================
-- 01_create_database.sql
-- Purpose: Create the RetailOperationalAnalytics database and schemas
--          (staging and reporting) in Microsoft SQL Server.
-- ============================================================================

IF DB_ID(N'RetailOperationalAnalytics') IS NULL
BEGIN
    CREATE DATABASE RetailOperationalAnalytics;
END;
GO

USE RetailOperationalAnalytics;
GO

IF SCHEMA_ID(N'staging') IS NULL
BEGIN
    EXEC(N'CREATE SCHEMA staging');
END;
GO

IF SCHEMA_ID(N'reporting') IS NULL
BEGIN
    EXEC(N'CREATE SCHEMA reporting');
END;
GO
