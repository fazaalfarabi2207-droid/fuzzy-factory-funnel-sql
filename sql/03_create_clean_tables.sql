/* =============================================================================
   Script 03 : Create the clean, typed tables (schema mff)
   -----------------------------------------------------------------------------
   Design notes
   - Integer surrogate IDs from the source are kept as primary keys.
   - Timestamps -> DATETIME2(0); money -> DECIMAL(10,2) (USD).
   - Marketing parameters stored in the source as the text 'NULL' are stored
     as real NULLs.
   - website_sessions.channel_group is a PERSISTED computed column, so every
     query and dashboard uses exactly the same channel definition:
       paid_nonbrand  : utm_campaign = 'nonbrand'
       paid_brand     : utm_campaign = 'brand'
       paid_social    : utm_source   = 'socialbook'
       organic_search : no UTM tags, but a search engine referer
       direct_type_in : no UTM tags and no referer
   - mff.pages is a small dimension table that maps each URL to its page type
     and funnel step. It is built in script 04 from the URLs in the data.
   This script is safe to re-run (views are dropped first, then the tables).
============================================================================= */

USE FuzzyFactory;
GO

DROP VIEW     IF EXISTS rpt.vw_daily_kpis;
DROP VIEW     IF EXISTS rpt.vw_order_items_enriched;
DROP VIEW     IF EXISTS rpt.vw_order_summary;
DROP VIEW     IF EXISTS rpt.vw_session_summary;
DROP FUNCTION IF EXISTS rpt.fn_two_proportion_ztest;
DROP FUNCTION IF EXISTS rpt.fn_normal_cdf;
DROP TABLE IF EXISTS mff.order_item_refunds;
DROP TABLE IF EXISTS mff.order_items;
DROP TABLE IF EXISTS mff.orders;
DROP TABLE IF EXISTS mff.website_pageviews;
DROP TABLE IF EXISTS mff.website_sessions;
DROP TABLE IF EXISTS mff.pages;
DROP TABLE IF EXISTS mff.products;
GO

CREATE TABLE mff.products (
    product_id    TINYINT      NOT NULL,
    product_name  VARCHAR(50)  NOT NULL,
    launched_at   DATETIME2(0) NOT NULL,
    CONSTRAINT PK_products PRIMARY KEY (product_id),
    CONSTRAINT UQ_products_name UNIQUE (product_name)
);

CREATE TABLE mff.pages (
    pageview_url  VARCHAR(50)  NOT NULL,
    page_type     VARCHAR(20)  NOT NULL,   -- landing, products, product_detail, cart, shipping, billing, thank_you
    funnel_step   TINYINT      NOT NULL,   -- 1 = landing ... 7 = thank you
    product_id    TINYINT      NULL,       -- only for product detail pages
    CONSTRAINT PK_pages PRIMARY KEY (pageview_url),
    CONSTRAINT FK_pages_products FOREIGN KEY (product_id) REFERENCES mff.products (product_id),
    CONSTRAINT CK_pages_step CHECK (funnel_step BETWEEN 1 AND 7)
);

CREATE TABLE mff.website_sessions (
    website_session_id  INT          NOT NULL,
    created_at          DATETIME2(0) NOT NULL,
    user_id             INT          NOT NULL,
    is_repeat_session   BIT          NOT NULL,
    utm_source          VARCHAR(20)  NULL,
    utm_campaign        VARCHAR(20)  NULL,
    utm_content         VARCHAR(20)  NULL,
    device_type         VARCHAR(10)  NOT NULL,
    http_referer        VARCHAR(50)  NULL,
    channel_group AS (CAST(CASE
                          WHEN utm_campaign = 'nonbrand'                         THEN 'paid_nonbrand'
                          WHEN utm_campaign = 'brand'                            THEN 'paid_brand'
                          WHEN utm_source   = 'socialbook'                       THEN 'paid_social'
                          WHEN utm_source IS NULL AND http_referer IS NOT NULL   THEN 'organic_search'
                          WHEN utm_source IS NULL AND http_referer IS NULL       THEN 'direct_type_in'
                          ELSE 'other' END AS VARCHAR(20))) PERSISTED,
    CONSTRAINT PK_website_sessions PRIMARY KEY (website_session_id),
    CONSTRAINT CK_sessions_device CHECK (device_type IN ('desktop', 'mobile'))
);

CREATE TABLE mff.website_pageviews (
    website_pageview_id INT          NOT NULL,
    created_at          DATETIME2(0) NOT NULL,
    website_session_id  INT          NOT NULL,
    pageview_url        VARCHAR(50)  NOT NULL,
    CONSTRAINT PK_website_pageviews PRIMARY KEY (website_pageview_id),
    CONSTRAINT FK_pageviews_sessions FOREIGN KEY (website_session_id) REFERENCES mff.website_sessions (website_session_id),
    CONSTRAINT FK_pageviews_pages    FOREIGN KEY (pageview_url)       REFERENCES mff.pages (pageview_url)
);

CREATE TABLE mff.orders (
    order_id            INT           NOT NULL,
    created_at          DATETIME2(0)  NOT NULL,
    website_session_id  INT           NOT NULL,
    user_id             INT           NOT NULL,
    primary_product_id  TINYINT       NOT NULL,
    items_purchased     TINYINT       NOT NULL,
    price_usd           DECIMAL(10,2) NOT NULL,
    cogs_usd            DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_orders PRIMARY KEY (order_id),
    CONSTRAINT UQ_orders_session UNIQUE (website_session_id),        -- one order per session
    CONSTRAINT FK_orders_sessions FOREIGN KEY (website_session_id) REFERENCES mff.website_sessions (website_session_id),
    CONSTRAINT FK_orders_products FOREIGN KEY (primary_product_id) REFERENCES mff.products (product_id),
    CONSTRAINT CK_orders_amounts  CHECK (price_usd >= 0 AND cogs_usd >= 0 AND items_purchased >= 1)
);

CREATE TABLE mff.order_items (
    order_item_id    INT           NOT NULL,
    created_at       DATETIME2(0)  NOT NULL,
    order_id         INT           NOT NULL,
    product_id       TINYINT       NOT NULL,
    is_primary_item  BIT           NOT NULL,
    price_usd        DECIMAL(10,2) NOT NULL,
    cogs_usd         DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_order_items PRIMARY KEY (order_item_id),
    CONSTRAINT FK_order_items_orders   FOREIGN KEY (order_id)   REFERENCES mff.orders (order_id),
    CONSTRAINT FK_order_items_products FOREIGN KEY (product_id) REFERENCES mff.products (product_id),
    CONSTRAINT CK_order_items_amounts  CHECK (price_usd >= 0 AND cogs_usd >= 0)
);

CREATE TABLE mff.order_item_refunds (
    order_item_refund_id INT           NOT NULL,
    created_at           DATETIME2(0)  NOT NULL,
    order_item_id        INT           NOT NULL,
    order_id             INT           NOT NULL,
    refund_amount_usd    DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_order_item_refunds PRIMARY KEY (order_item_refund_id),
    CONSTRAINT UQ_refunds_item UNIQUE (order_item_id),                -- an item is refunded at most once
    CONSTRAINT FK_refunds_items  FOREIGN KEY (order_item_id) REFERENCES mff.order_items (order_item_id),
    CONSTRAINT FK_refunds_orders FOREIGN KEY (order_id)      REFERENCES mff.orders (order_id),
    CONSTRAINT CK_refunds_amount CHECK (refund_amount_usd > 0)
);
GO

/* Indexes for the session-level funnel logic and the time filters. */
CREATE INDEX IX_pageviews_session  ON mff.website_pageviews (website_session_id, website_pageview_id) INCLUDE (pageview_url, created_at);
CREATE INDEX IX_pageviews_url      ON mff.website_pageviews (pageview_url) INCLUDE (website_session_id, created_at);
CREATE INDEX IX_sessions_created   ON mff.website_sessions (created_at) INCLUDE (channel_group, device_type, is_repeat_session, user_id);
CREATE INDEX IX_sessions_user      ON mff.website_sessions (user_id, created_at);
CREATE INDEX IX_order_items_order  ON mff.order_items (order_id) INCLUDE (product_id, is_primary_item, price_usd, cogs_usd);
GO

SELECT t.name AS table_name,
       (SELECT COUNT(*) FROM sys.columns c WHERE c.object_id = t.object_id)           AS columns,
       (SELECT COUNT(*) FROM sys.foreign_keys f WHERE f.parent_object_id = t.object_id) AS foreign_keys
FROM sys.tables t
WHERE t.schema_id = SCHEMA_ID(N'mff')
ORDER BY t.name;
GO
