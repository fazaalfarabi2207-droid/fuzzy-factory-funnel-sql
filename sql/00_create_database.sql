/* =============================================================================
   Maven Fuzzy Factory - Web Marketing & Conversion Funnel Analysis
   Script 00 : Create database and schemas
   Target    : Microsoft SQL Server 2017 or newer
   Run in    : SQL Server Management Studio (SSMS)
   -----------------------------------------------------------------------------
   Schemas
     stg : raw staging tables, every column is text, loaded 1:1 from the CSVs
     mff : clean, typed tables with keys and constraints (mff = Maven Fuzzy Factory)
     rpt : reporting views and helper functions used by the analysis and dashboards
   This script is safe to re-run.
============================================================================= */

USE master;
GO

/* 1. Version check: BULK INSERT ... FORMAT = 'CSV' and TRIM() need SQL Server 2017+. */
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS INT) < 14
BEGIN
    RAISERROR(N'This project needs SQL Server 2017 or newer. Run SELECT @@VERSION to check your version.', 16, 1);
    SET NOEXEC ON;
END;
GO

/* 2. Create the database (only if it does not exist yet). */
IF DB_ID(N'FuzzyFactory') IS NULL
BEGIN
    CREATE DATABASE FuzzyFactory;
    PRINT N'Database FuzzyFactory created.';
END
ELSE
    PRINT N'Database FuzzyFactory already exists - reusing it.';
GO

ALTER DATABASE FuzzyFactory SET RECOVERY SIMPLE;
GO

USE FuzzyFactory;
GO

/* 3. Create schemas. */
IF SCHEMA_ID(N'stg') IS NULL EXEC (N'CREATE SCHEMA stg AUTHORIZATION dbo;');
IF SCHEMA_ID(N'mff') IS NULL EXEC (N'CREATE SCHEMA mff AUTHORIZATION dbo;');
IF SCHEMA_ID(N'rpt') IS NULL EXEC (N'CREATE SCHEMA rpt AUTHORIZATION dbo;');
GO

SELECT
    DB_NAME()                                              AS database_name,
    CAST(SERVERPROPERTY('ProductVersion') AS NVARCHAR(50)) AS sql_server_version,
    CAST(SERVERPROPERTY('Edition') AS NVARCHAR(100))       AS sql_server_edition,
    (SELECT STRING_AGG(name, N', ') FROM sys.schemas WHERE name IN (N'stg', N'mff', N'rpt')) AS project_schemas;
GO

SET NOEXEC OFF;
GO
