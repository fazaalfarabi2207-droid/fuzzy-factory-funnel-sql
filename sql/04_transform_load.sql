/* =============================================================================
   Script 04 : Clean, convert and load staging -> mff (typed tables)
   -----------------------------------------------------------------------------
   Cleaning rules (documented in docs/data_quality_report.md)
   R1  Every value: remove CR/LF left by line endings, trim spaces,
       empty string -> NULL.
   R2  The literal text 'NULL' in utm_source, utm_campaign, utm_content and
       http_referer becomes a real NULL (it means "no tag", not a value).
   R3  Timestamps parsed with ISO style 120 (yyyy-mm-dd hh:mi:ss).
   R4  Money stored as DECIMAL(10,2) USD; flags stored as BIT.
   R5  products.created_at is the launch timestamp -> products.launched_at.
   R6  mff.pages is built from every distinct URL in the pageviews:
         /home, /lander-N          -> landing         (step 1)
         /products                 -> products        (step 2)
         /the-<product-name>       -> product_detail  (step 3, linked to product)
         /cart                     -> cart            (step 4)
         /shipping                 -> shipping        (step 5)
         /billing, /billing-N      -> billing         (step 6)
         /thank-you-for-your-order -> thank_you       (step 7)
       An unknown URL stops the load with an error instead of being guessed.
   The load runs in one transaction: either every table loads or none.
   This script is safe to re-run.
============================================================================= */

USE FuzzyFactory;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    /* 0. Empty the clean tables (children first) */
    DELETE FROM mff.order_item_refunds;
    DELETE FROM mff.order_items;
    DELETE FROM mff.orders;
    DELETE FROM mff.website_pageviews;
    DELETE FROM mff.website_sessions;
    DELETE FROM mff.pages;
    DELETE FROM mff.products;

    /* 1. Products (R1, R3, R5) */
    INSERT INTO mff.products (product_id, product_name, launched_at)
    SELECT
        TRY_CONVERT(TINYINT, TRIM(REPLACE(REPLACE(product_id, CHAR(13), N''), CHAR(10), N''))),
        TRIM(REPLACE(REPLACE(product_name, CHAR(13), N''), CHAR(10), N'')),
        TRY_CONVERT(DATETIME2(0), TRIM(REPLACE(REPLACE(created_at, CHAR(13), N''), CHAR(10), N'')), 120)
    FROM stg.products;

    /* 2. Page dimension (R6) */
    WITH urls AS (
        SELECT DISTINCT TRIM(REPLACE(REPLACE(pageview_url, CHAR(13), N''), CHAR(10), N'')) AS pageview_url
        FROM stg.website_pageviews
    ),
    mapped AS (
        SELECT u.pageview_url,
               CASE WHEN u.pageview_url = '/home' OR u.pageview_url LIKE '/lander-%' THEN 'landing'
                    WHEN u.pageview_url = '/products'                                THEN 'products'
                    WHEN p.product_id IS NOT NULL                                    THEN 'product_detail'
                    WHEN u.pageview_url = '/cart'                                    THEN 'cart'
                    WHEN u.pageview_url = '/shipping'                                THEN 'shipping'
                    WHEN u.pageview_url LIKE '/billing%'                             THEN 'billing'
                    WHEN u.pageview_url = '/thank-you-for-your-order'                THEN 'thank_you'
               END AS page_type,
               p.product_id
        FROM urls u
        LEFT JOIN mff.products p   -- '/the-original-mr-fuzzy' <-> 'The Original Mr. Fuzzy'
               ON u.pageview_url = '/' + LOWER(REPLACE(REPLACE(p.product_name, '.', ''), ' ', '-'))
    )
    INSERT INTO mff.pages (pageview_url, page_type, funnel_step, product_id)
    SELECT pageview_url,
           page_type,
           CASE page_type WHEN 'landing'        THEN 1
                          WHEN 'products'       THEN 2
                          WHEN 'product_detail' THEN 3
                          WHEN 'cart'           THEN 4
                          WHEN 'shipping'       THEN 5
                          WHEN 'billing'        THEN 6
                          WHEN 'thank_you'      THEN 7 END,
           product_id
    FROM mapped
    WHERE page_type IS NOT NULL;

    IF EXISTS (SELECT 1
               FROM (SELECT DISTINCT TRIM(REPLACE(REPLACE(pageview_url, CHAR(13), N''), CHAR(10), N'')) AS url
                     FROM stg.website_pageviews) s
               WHERE NOT EXISTS (SELECT 1 FROM mff.pages p WHERE p.pageview_url = s.url))
        THROW 50001, N'Unknown pageview_url found. Add it to the page mapping in script 04 (rule R6).', 1;

    /* 3. Website sessions (R1, R2, R3, R4) */
    INSERT INTO mff.website_sessions (website_session_id, created_at, user_id, is_repeat_session,
                                      utm_source, utm_campaign, utm_content, device_type, http_referer)
    SELECT
        TRY_CONVERT(INT, TRIM(REPLACE(REPLACE(website_session_id, CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DATETIME2(0), TRIM(REPLACE(REPLACE(created_at, CHAR(13), N''), CHAR(10), N'')), 120),
        TRY_CONVERT(INT, TRIM(REPLACE(REPLACE(user_id, CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(BIT, TRIM(REPLACE(REPLACE(is_repeat_session, CHAR(13), N''), CHAR(10), N''))),
        NULLIF(NULLIF(TRIM(REPLACE(REPLACE(utm_source,   CHAR(13), N''), CHAR(10), N'')), N''), N'NULL'),
        NULLIF(NULLIF(TRIM(REPLACE(REPLACE(utm_campaign, CHAR(13), N''), CHAR(10), N'')), N''), N'NULL'),
        NULLIF(NULLIF(TRIM(REPLACE(REPLACE(utm_content,  CHAR(13), N''), CHAR(10), N'')), N''), N'NULL'),
        LOWER(TRIM(REPLACE(REPLACE(device_type, CHAR(13), N''), CHAR(10), N''))),
        NULLIF(NULLIF(TRIM(REPLACE(REPLACE(http_referer, CHAR(13), N''), CHAR(10), N'')), N''), N'NULL')
    FROM stg.website_sessions;

    /* 4. Website pageviews (R1, R3) */
    INSERT INTO mff.website_pageviews (website_pageview_id, created_at, website_session_id, pageview_url)
    SELECT
        TRY_CONVERT(INT, TRIM(REPLACE(REPLACE(website_pageview_id, CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DATETIME2(0), TRIM(REPLACE(REPLACE(created_at, CHAR(13), N''), CHAR(10), N'')), 120),
        TRY_CONVERT(INT, TRIM(REPLACE(REPLACE(website_session_id, CHAR(13), N''), CHAR(10), N''))),
        TRIM(REPLACE(REPLACE(pageview_url, CHAR(13), N''), CHAR(10), N''))
    FROM stg.website_pageviews;

    /* 5. Orders (R1, R3, R4) */
    INSERT INTO mff.orders (order_id, created_at, website_session_id, user_id, primary_product_id,
                            items_purchased, price_usd, cogs_usd)
    SELECT
        TRY_CONVERT(INT,           TRIM(REPLACE(REPLACE(order_id,           CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DATETIME2(0),  TRIM(REPLACE(REPLACE(created_at,         CHAR(13), N''), CHAR(10), N'')), 120),
        TRY_CONVERT(INT,           TRIM(REPLACE(REPLACE(website_session_id, CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(INT,           TRIM(REPLACE(REPLACE(user_id,            CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(TINYINT,       TRIM(REPLACE(REPLACE(primary_product_id, CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(TINYINT,       TRIM(REPLACE(REPLACE(items_purchased,    CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DECIMAL(10,2), TRIM(REPLACE(REPLACE(price_usd,          CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DECIMAL(10,2), TRIM(REPLACE(REPLACE(cogs_usd,           CHAR(13), N''), CHAR(10), N'')))
    FROM stg.orders;

    /* 6. Order items (R1, R3, R4) */
    INSERT INTO mff.order_items (order_item_id, created_at, order_id, product_id, is_primary_item, price_usd, cogs_usd)
    SELECT
        TRY_CONVERT(INT,           TRIM(REPLACE(REPLACE(order_item_id,   CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DATETIME2(0),  TRIM(REPLACE(REPLACE(created_at,      CHAR(13), N''), CHAR(10), N'')), 120),
        TRY_CONVERT(INT,           TRIM(REPLACE(REPLACE(order_id,        CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(TINYINT,       TRIM(REPLACE(REPLACE(product_id,      CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(BIT,           TRIM(REPLACE(REPLACE(is_primary_item, CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DECIMAL(10,2), TRIM(REPLACE(REPLACE(price_usd,       CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DECIMAL(10,2), TRIM(REPLACE(REPLACE(cogs_usd,        CHAR(13), N''), CHAR(10), N'')))
    FROM stg.order_items;

    /* 7. Order item refunds (R1, R3, R4) */
    INSERT INTO mff.order_item_refunds (order_item_refund_id, created_at, order_item_id, order_id, refund_amount_usd)
    SELECT
        TRY_CONVERT(INT,           TRIM(REPLACE(REPLACE(order_item_refund_id, CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DATETIME2(0),  TRIM(REPLACE(REPLACE(created_at,           CHAR(13), N''), CHAR(10), N'')), 120),
        TRY_CONVERT(INT,           TRIM(REPLACE(REPLACE(order_item_id,        CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(INT,           TRIM(REPLACE(REPLACE(order_id,             CHAR(13), N''), CHAR(10), N''))),
        TRY_CONVERT(DECIMAL(10,2), TRIM(REPLACE(REPLACE(refund_amount_usd,    CHAR(13), N''), CHAR(10), N'')))
    FROM stg.order_item_refunds;

    COMMIT TRANSACTION;
    PRINT N'Transform & load finished successfully.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'Load FAILED and was rolled back. Nothing was changed in the mff tables.';
    THROW;
END CATCH;
GO

SELECT 1 AS sort_order, N'mff.products' AS table_name, COUNT(*) AS row_count FROM mff.products
UNION ALL SELECT 2, N'mff.pages',              COUNT(*) FROM mff.pages
UNION ALL SELECT 3, N'mff.website_sessions',   COUNT(*) FROM mff.website_sessions
UNION ALL SELECT 4, N'mff.website_pageviews',  COUNT(*) FROM mff.website_pageviews
UNION ALL SELECT 5, N'mff.orders',             COUNT(*) FROM mff.orders
UNION ALL SELECT 6, N'mff.order_items',        COUNT(*) FROM mff.order_items
UNION ALL SELECT 7, N'mff.order_item_refunds', COUNT(*) FROM mff.order_item_refunds
ORDER BY sort_order;
GO
