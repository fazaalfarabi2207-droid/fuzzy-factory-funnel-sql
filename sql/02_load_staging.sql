/* =============================================================================
   Script 02 : Load the 6 CSV files into the staging tables (BULK INSERT)
   -----------------------------------------------------------------------------
   BEFORE YOU RUN
   1. Copy the 6 data CSV files to a folder the SQL Server SERVICE can read.
      Recommended: C:\mff_data\  (see HOW_TO_RUN.md, step 1).
      Folders inside C:\Users\<you>\Downloads are usually NOT readable by the
      service account.
   2. Set @DataPath below if you use another folder.

   What the script does
   - Empties each staging table and loads it with RFC-4180 CSV parsing
     (FORMAT = 'CSV', handles the quoted timestamps in website_pageviews),
     UTF-8 code page, header row skipped, MAXERRORS = 0 (fail loudly).
   - Compares loaded rows with the expected row count and prints a status table.

   Row terminators (checked on the original Maven files):
   website_pageviews.csv uses LF (0x0a); the other five files use CRLF (0x0d0a).
   If a file fails or shows ROW MISMATCH, swap its terminator in @files.
============================================================================= */

USE FuzzyFactory;
GO

SET NOCOUNT ON;

/* >>> CHANGE THIS PATH IF NEEDED (keep the trailing backslash) <<< */
DECLARE @DataPath NVARCHAR(400) = N'C:\mff_data\';

IF RIGHT(@DataPath, 1) <> N'\' SET @DataPath += N'\';

DECLARE @files TABLE (
    load_order      INT           NOT NULL PRIMARY KEY,
    target_table    NVARCHAR(128) NOT NULL,
    file_name       NVARCHAR(200) NOT NULL,
    row_terminator  VARCHAR(10)   NOT NULL,
    expected_rows   INT           NOT NULL
);

INSERT INTO @files (load_order, target_table, file_name, row_terminator, expected_rows)
VALUES
    (1, N'stg.products',           N'products.csv',           '0x0d0a',       4),
    (2, N'stg.website_sessions',   N'website_sessions.csv',   '0x0d0a',  472871),
    (3, N'stg.website_pageviews',  N'website_pageviews.csv',  '0x0a',   1188124),
    (4, N'stg.orders',             N'orders.csv',             '0x0d0a',   32313),
    (5, N'stg.order_items',        N'order_items.csv',        '0x0d0a',   40025),
    (6, N'stg.order_item_refunds', N'order_item_refunds.csv', '0x0d0a',    1731);

DECLARE @log TABLE (
    load_order     INT,
    target_table   NVARCHAR(128),
    file_name      NVARCHAR(200),
    expected_rows  INT,
    loaded_rows    INT,
    seconds        INT,
    status         NVARCHAR(20),
    error_message  NVARCHAR(2000)
);

DECLARE @i INT = 1, @max INT = (SELECT MAX(load_order) FROM @files);
DECLARE @table NVARCHAR(128), @file NVARCHAR(200), @rt VARCHAR(10), @expected INT;
DECLARE @sql NVARCHAR(MAX), @count INT, @started DATETIME2;

WHILE @i <= @max
BEGIN
    SELECT @table = target_table, @file = file_name, @rt = row_terminator, @expected = expected_rows
    FROM @files WHERE load_order = @i;

    SET @started = SYSDATETIME();
    SET @count = NULL;

    BEGIN TRY
        SET @sql = N'TRUNCATE TABLE ' + @table + N';';
        EXEC sys.sp_executesql @sql;

        SET @sql = N'BULK INSERT ' + @table + N'
            FROM ''' + REPLACE(@DataPath + @file, N'''', N'''''') + N'''
            WITH (
                FORMAT          = ''CSV'',
                FIRSTROW        = 2,
                FIELDTERMINATOR = '','',
                FIELDQUOTE      = ''"'',
                ROWTERMINATOR   = ''' + @rt + N''',
                CODEPAGE        = ''65001'',
                MAXERRORS       = 0,
                TABLOCK
            );';
        EXEC sys.sp_executesql @sql;

        SET @sql = N'SELECT @c = COUNT(*) FROM ' + @table + N';';
        EXEC sys.sp_executesql @sql, N'@c INT OUTPUT', @c = @count OUTPUT;

        INSERT INTO @log
        VALUES (@i, @table, @file, @expected, @count, DATEDIFF(SECOND, @started, SYSDATETIME()),
                CASE WHEN @count = @expected THEN N'OK' ELSE N'ROW MISMATCH' END, NULL);
    END TRY
    BEGIN CATCH
        INSERT INTO @log
        VALUES (@i, @table, @file, @expected, @count, DATEDIFF(SECOND, @started, SYSDATETIME()),
                N'FAILED', CONCAT(N'Msg ', ERROR_NUMBER(), N': ', ERROR_MESSAGE()));
    END CATCH;

    PRINT CONCAT(N'[', @i, N'/', @max, N'] ', @file, N' -> ', @table, N' : ',
                 COALESCE(CAST(@count AS NVARCHAR(20)), N'-'), N' rows');
    SET @i += 1;
END;

SELECT load_order, file_name, target_table, expected_rows, loaded_rows, seconds, status, error_message
FROM @log
ORDER BY load_order;

IF EXISTS (SELECT 1 FROM @log WHERE status <> N'OK')
    RAISERROR(N'At least one file did not load correctly. Read the error_message column and HOW_TO_RUN.md (Troubleshooting).', 16, 1);
ELSE
    PRINT N'All 6 files loaded with the expected row counts. Continue with script 03.';
GO
