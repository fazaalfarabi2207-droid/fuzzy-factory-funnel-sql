/* =============================================================================
   Script 05 : Data quality checks
   -----------------------------------------------------------------------------
   Result sets
     1. Load reconciliation : staging rows vs clean rows, conversion failures
     2. Integrity & logic   : keys, money, timeline and funnel consistency
                              (status PASS when the result equals the expected
                               value, INFO for descriptive counts)
     3. Monthly coverage    : sessions and orders per month, used to choose the
                              analysis period (complete months only)
   Read-only: this script does not change any data.
============================================================================= */

USE FuzzyFactory;
GO

SET NOCOUNT ON;

/* ---------------------------------------------------------------------------
   1. LOAD RECONCILIATION
--------------------------------------------------------------------------- */
DROP TABLE IF EXISTS #recon;
CREATE TABLE #recon (check_id VARCHAR(5), check_name NVARCHAR(200), staging_value BIGINT, clean_value BIGINT);

INSERT INTO #recon
SELECT 'L01', N'Rows: products',                (SELECT COUNT(*) FROM stg.products),           (SELECT COUNT(*) FROM mff.products)
UNION ALL SELECT 'L02', N'Rows: website_sessions',   (SELECT COUNT(*) FROM stg.website_sessions),   (SELECT COUNT(*) FROM mff.website_sessions)
UNION ALL SELECT 'L03', N'Rows: website_pageviews',  (SELECT COUNT(*) FROM stg.website_pageviews),  (SELECT COUNT(*) FROM mff.website_pageviews)
UNION ALL SELECT 'L04', N'Rows: orders',             (SELECT COUNT(*) FROM stg.orders),             (SELECT COUNT(*) FROM mff.orders)
UNION ALL SELECT 'L05', N'Rows: order_items',        (SELECT COUNT(*) FROM stg.order_items),        (SELECT COUNT(*) FROM mff.order_items)
UNION ALL SELECT 'L06', N'Rows: order_item_refunds', (SELECT COUNT(*) FROM stg.order_item_refunds), (SELECT COUNT(*) FROM mff.order_item_refunds)
UNION ALL SELECT 'L07', N'Tagged values: utm_source (text other than NULL)',
          (SELECT COUNT(*) FROM stg.website_sessions WHERE TRIM(REPLACE(utm_source, CHAR(13), N'')) NOT IN (N'', N'NULL')),
          (SELECT COUNT(utm_source) FROM mff.website_sessions)
UNION ALL SELECT 'L08', N'Tagged values: http_referer (text other than NULL)',
          (SELECT COUNT(*) FROM stg.website_sessions WHERE TRIM(REPLACE(REPLACE(http_referer, CHAR(13), N''), CHAR(10), N'')) NOT IN (N'', N'NULL')),
          (SELECT COUNT(http_referer) FROM mff.website_sessions)
UNION ALL SELECT 'L09', N'Distinct URLs in pageviews vs rows in mff.pages',
          (SELECT COUNT(DISTINCT TRIM(REPLACE(REPLACE(pageview_url, CHAR(13), N''), CHAR(10), N''))) FROM stg.website_pageviews),
          (SELECT COUNT(*) FROM mff.pages)
UNION ALL SELECT 'L10', N'Revenue: SUM(orders.price_usd) in cents',
          (SELECT SUM(CAST(ROUND(TRY_CONVERT(DECIMAL(10,2), TRIM(REPLACE(price_usd, CHAR(13), N''))) * 100, 0) AS BIGINT)) FROM stg.orders),
          (SELECT SUM(CAST(price_usd * 100 AS BIGINT)) FROM mff.orders);

SELECT check_id, check_name, staging_value, clean_value,
       CASE WHEN staging_value = clean_value THEN 'PASS' ELSE 'FAIL' END AS status
FROM #recon
ORDER BY check_id;

/* ---------------------------------------------------------------------------
   2. INTEGRITY & LOGIC CHECKS
--------------------------------------------------------------------------- */
DROP TABLE IF EXISTS #dq;
CREATE TABLE #dq (check_id VARCHAR(5), area NVARCHAR(30), check_description NVARCHAR(200), result BIGINT, expected BIGINT);

/* --- Keys & money --- */
INSERT INTO #dq
SELECT 'K01', N'Orders', N'Orders whose item totals differ from the order (price, cost, item count)', COUNT(*), 0
FROM mff.orders o
JOIN (SELECT order_id, SUM(price_usd) AS price, SUM(cogs_usd) AS cogs, COUNT(*) AS n
      FROM mff.order_items GROUP BY order_id) i ON i.order_id = o.order_id
WHERE o.price_usd <> i.price OR o.cogs_usd <> i.cogs OR o.items_purchased <> i.n;

INSERT INTO #dq
SELECT 'K02', N'Orders', N'Orders without exactly one primary item', COUNT(*), 0
FROM (SELECT order_id, SUM(CAST(is_primary_item AS INT)) AS primaries FROM mff.order_items GROUP BY order_id) x
WHERE primaries <> 1;

INSERT INTO #dq
SELECT 'K03', N'Orders', N'Orders whose primary_product_id differs from the primary item', COUNT(*), 0
FROM mff.orders o
JOIN mff.order_items i ON i.order_id = o.order_id AND i.is_primary_item = 1
WHERE i.product_id <> o.primary_product_id;

INSERT INTO #dq
SELECT 'K04', N'Orders', N'Orders whose user differs from the session user', COUNT(*), 0
FROM mff.orders o
JOIN mff.website_sessions s ON s.website_session_id = o.website_session_id
WHERE s.user_id <> o.user_id;

INSERT INTO #dq
SELECT 'K05', N'Refunds', N'Refunds whose amount differs from the item price', COUNT(*), 0
FROM mff.order_item_refunds r
JOIN mff.order_items i ON i.order_item_id = r.order_item_id
WHERE r.refund_amount_usd <> i.price_usd;

INSERT INTO #dq
SELECT 'K06', N'Refunds', N'Refunds whose order_id differs from the item''s order', COUNT(*), 0
FROM mff.order_item_refunds r
JOIN mff.order_items i ON i.order_item_id = r.order_item_id
WHERE r.order_id <> i.order_id;

INSERT INTO #dq
SELECT 'K07', N'Sessions', N'Sessions without any pageview', COUNT(*), 0
FROM mff.website_sessions s
WHERE NOT EXISTS (SELECT 1 FROM mff.website_pageviews p WHERE p.website_session_id = s.website_session_id);

/* --- Timeline --- */
INSERT INTO #dq
SELECT 'T01', N'Timeline', N'Orders placed before their session started', COUNT(*), 0
FROM mff.orders o
JOIN mff.website_sessions s ON s.website_session_id = o.website_session_id
WHERE o.created_at < s.created_at;

INSERT INTO #dq
SELECT 'T02', N'Timeline', N'Sessions whose first pageview time differs from the session start', COUNT(*), 0
FROM mff.website_sessions s
JOIN (SELECT website_session_id, MIN(created_at) AS first_pv FROM mff.website_pageviews GROUP BY website_session_id) p
  ON p.website_session_id = s.website_session_id
WHERE p.first_pv <> s.created_at;

INSERT INTO #dq
SELECT 'T03', N'Timeline', N'Refunds issued before the item was ordered', COUNT(*), 0
FROM mff.order_item_refunds r
JOIN mff.order_items i ON i.order_item_id = r.order_item_id
WHERE r.created_at < i.created_at;

INSERT INTO #dq
SELECT 'T04', N'Timeline', N'Items sold before the product launch date', COUNT(*), 0
FROM mff.order_items i
JOIN mff.products p ON p.product_id = i.product_id
WHERE i.created_at < p.launched_at;

INSERT INTO #dq
SELECT 'T05', N'Timeline', N'Users whose first session is flagged as repeat, or later sessions flagged as new', COUNT(*), 0
FROM (SELECT is_repeat_session,
             ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY created_at, website_session_id) AS session_number
      FROM mff.website_sessions) x
WHERE (session_number = 1 AND is_repeat_session = 1)
   OR (session_number > 1 AND is_repeat_session = 0);

/* --- Funnel --- */
INSERT INTO #dq
SELECT 'F01', N'Funnel', N'Orders whose session never reached the thank-you page', COUNT(*), 0
FROM mff.orders o
WHERE NOT EXISTS (SELECT 1 FROM mff.website_pageviews p
                  WHERE p.website_session_id = o.website_session_id
                    AND p.pageview_url = '/thank-you-for-your-order');

INSERT INTO #dq
SELECT 'F02', N'Funnel', N'Thank-you pageviews with no order', COUNT(*), 0
FROM mff.website_pageviews p
WHERE p.pageview_url = '/thank-you-for-your-order'
  AND NOT EXISTS (SELECT 1 FROM mff.orders o WHERE o.website_session_id = p.website_session_id);

INSERT INTO #dq
SELECT 'F03', N'Funnel', N'Sessions whose pages do not follow the funnel order 1,2,3... without gaps', COUNT(DISTINCT website_session_id), 0
FROM (SELECT p.website_session_id,
             g.funnel_step,
             ROW_NUMBER() OVER (PARTITION BY p.website_session_id ORDER BY p.website_pageview_id) AS page_number
      FROM mff.website_pageviews p
      JOIN mff.pages g ON g.pageview_url = p.pageview_url) x
WHERE funnel_step <> page_number;

INSERT INTO #dq
SELECT 'F04', N'Funnel', N'Sessions with the same page viewed twice', COUNT(*), 0
FROM (SELECT website_session_id, pageview_url FROM mff.website_pageviews
      GROUP BY website_session_id, pageview_url HAVING COUNT(*) > 1) x;

/* --- Descriptive (INFO) --- */
INSERT INTO #dq
SELECT 'I01', N'Marketing', N'Sessions with the literal text ''NULL'' in utm_source (stored as NULL)',
       (SELECT COUNT(*) FROM stg.website_sessions WHERE TRIM(utm_source) = N'NULL'), NULL;

INSERT INTO #dq
SELECT 'I02', N'Marketing', N'Untagged sessions from a search engine (organic search)', COUNT(*), NULL
FROM mff.website_sessions WHERE channel_group = 'organic_search';

INSERT INTO #dq
SELECT 'I03', N'Marketing', N'Untagged sessions without referer (direct type-in)', COUNT(*), NULL
FROM mff.website_sessions WHERE channel_group = 'direct_type_in';

INSERT INTO #dq
SELECT 'I04', N'Customers', N'Users with more than one session', COUNT(*), NULL
FROM (SELECT user_id FROM mff.website_sessions GROUP BY user_id HAVING COUNT(*) > 1) x;

INSERT INTO #dq
SELECT 'I05', N'Customers', N'Users with more than one order', COUNT(*), NULL
FROM (SELECT user_id FROM mff.orders GROUP BY user_id HAVING COUNT(*) > 1) x;

SELECT check_id, area, check_description, result, expected,
       CASE WHEN expected IS NULL THEN 'INFO'
            WHEN result = expected THEN 'PASS'
            ELSE 'REVIEW' END AS status
FROM #dq
ORDER BY CASE LEFT(check_id, 1) WHEN 'K' THEN 1 WHEN 'T' THEN 2 WHEN 'F' THEN 3 ELSE 4 END, check_id;

/* ---------------------------------------------------------------------------
   3. MONTHLY COVERAGE
   Data starts 2012-03-19 and ends 2015-03-19. Trend analyses use the 35
   complete months from 2012-04 to 2015-02.
--------------------------------------------------------------------------- */
WITH s AS (
    SELECT DATEFROMPARTS(YEAR(created_at), MONTH(created_at), 1) AS month_start, COUNT(*) AS sessions
    FROM mff.website_sessions
    GROUP BY DATEFROMPARTS(YEAR(created_at), MONTH(created_at), 1)
),
o AS (
    SELECT DATEFROMPARTS(YEAR(created_at), MONTH(created_at), 1) AS month_start, COUNT(*) AS orders
    FROM mff.orders
    GROUP BY DATEFROMPARTS(YEAR(created_at), MONTH(created_at), 1)
)
SELECT CONVERT(CHAR(7), s.month_start, 120) AS [month],
       s.sessions,
       COALESCE(o.orders, 0)               AS orders,
       CASE WHEN s.month_start BETWEEN '2012-04-01' AND '2015-02-01'
            THEN 'in trend period' ELSE 'excluded from trends (incomplete month)' END AS trend_scope
FROM s
LEFT JOIN o ON o.month_start = s.month_start
ORDER BY s.month_start;

DROP TABLE IF EXISTS #recon;
DROP TABLE IF EXISTS #dq;
GO
