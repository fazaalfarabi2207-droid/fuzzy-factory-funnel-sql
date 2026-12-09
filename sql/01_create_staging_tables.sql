/* =============================================================================
   Script 01 : Create staging tables (schema stg)
   -----------------------------------------------------------------------------
   Every column is text so the import never fails on a value; conversion and
   cleaning happen in script 04. Column order MUST match each CSV file.
   This script is safe to re-run (tables are dropped and recreated).
============================================================================= */

USE FuzzyFactory;
GO

DROP TABLE IF EXISTS stg.website_sessions;
DROP TABLE IF EXISTS stg.website_pageviews;
DROP TABLE IF EXISTS stg.orders;
DROP TABLE IF EXISTS stg.order_items;
DROP TABLE IF EXISTS stg.order_item_refunds;
DROP TABLE IF EXISTS stg.products;
GO

-- website_sessions.csv (472,871 rows)
CREATE TABLE stg.website_sessions (
    website_session_id  NVARCHAR(20)  NULL,
    created_at          NVARCHAR(50)  NULL,
    user_id             NVARCHAR(20)  NULL,
    is_repeat_session   NVARCHAR(10)  NULL,
    utm_source          NVARCHAR(100) NULL,
    utm_campaign        NVARCHAR(100) NULL,
    utm_content         NVARCHAR(100) NULL,
    device_type         NVARCHAR(50)  NULL,
    http_referer        NVARCHAR(200) NULL
);

-- website_pageviews.csv (1,188,124 rows)
CREATE TABLE stg.website_pageviews (
    website_pageview_id NVARCHAR(20)  NULL,
    created_at          NVARCHAR(50)  NULL,
    website_session_id  NVARCHAR(20)  NULL,
    pageview_url        NVARCHAR(200) NULL
);

-- orders.csv (32,313 rows)
CREATE TABLE stg.orders (
    order_id            NVARCHAR(20) NULL,
    created_at          NVARCHAR(50) NULL,
    website_session_id  NVARCHAR(20) NULL,
    user_id             NVARCHAR(20) NULL,
    primary_product_id  NVARCHAR(20) NULL,
    items_purchased     NVARCHAR(20) NULL,
    price_usd           NVARCHAR(30) NULL,
    cogs_usd            NVARCHAR(30) NULL
);

-- order_items.csv (40,025 rows)
CREATE TABLE stg.order_items (
    order_item_id       NVARCHAR(20) NULL,
    created_at          NVARCHAR(50) NULL,
    order_id            NVARCHAR(20) NULL,
    product_id          NVARCHAR(20) NULL,
    is_primary_item     NVARCHAR(10) NULL,
    price_usd           NVARCHAR(30) NULL,
    cogs_usd            NVARCHAR(30) NULL
);

-- order_item_refunds.csv (1,731 rows)
CREATE TABLE stg.order_item_refunds (
    order_item_refund_id NVARCHAR(20) NULL,
    created_at           NVARCHAR(50) NULL,
    order_item_id        NVARCHAR(20) NULL,
    order_id             NVARCHAR(20) NULL,
    refund_amount_usd    NVARCHAR(30) NULL
);

-- products.csv (4 rows)
CREATE TABLE stg.products (
    product_id    NVARCHAR(20)  NULL,
    created_at    NVARCHAR(50)  NULL,
    product_name  NVARCHAR(200) NULL
);
GO

SELECT s.name AS schema_name, t.name AS table_name,
       (SELECT COUNT(*) FROM sys.columns c WHERE c.object_id = t.object_id) AS column_count
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name = N'stg'
ORDER BY t.name;
GO
