/* =============================================================================
   Script 06 : Reporting views and helper function (schema rpt)
   -----------------------------------------------------------------------------
   rpt.fn_normal_cdf            standard normal CDF, used for A/B test p-values
   rpt.fn_two_proportion_ztest  two-proportion z-test for A/B tests
   rpt.vw_session_summary       one row per website session (main analysis table)
   rpt.vw_order_summary         one row per order, with session context
   rpt.vw_order_items_enriched  one row per order item, with refund status
   rpt.vw_daily_kpis            one row per day x channel x device x new/repeat
                                (compact table for dashboards)

   Definitions used everywhere
   - Bounce            : a session with exactly one pageview.
   - Conversion (CVR)  : sessions with an order / sessions.
   - Revenue           : orders.price_usd (gross, before refunds).
   - Gross margin      : price_usd - cogs_usd.
   - Net revenue       : revenue - refunds.
   - Funnel flags      : reached_<step> = 1 when the session viewed that page
                         type (landing -> products -> product page -> cart ->
                         shipping -> billing -> thank you).
============================================================================= */

USE FuzzyFactory;
GO

/* ---------------------------------------------------------------------------
   Standard normal cumulative distribution function, Phi(z).
   Abramowitz & Stegun formula 26.2.17 (absolute error < 7.5e-8).
   Two-sided p-value of a z statistic = 2 * (1 - Phi(|z|)).
--------------------------------------------------------------------------- */
CREATE OR ALTER FUNCTION rpt.fn_normal_cdf (@z FLOAT)
RETURNS FLOAT
AS
BEGIN
    DECLARE @x   FLOAT = ABS(@z);
    DECLARE @t   FLOAT = 1.0 / (1.0 + 0.2316419 * @x);
    DECLARE @pdf FLOAT = EXP(-0.5 * @x * @x) / SQRT(2.0 * PI());
    DECLARE @cdf FLOAT = 1.0 - @pdf * ( 0.319381530 * @t
                                      - 0.356563782 * POWER(@t, 2)
                                      + 1.781477937 * POWER(@t, 3)
                                      - 1.821255978 * POWER(@t, 4)
                                      + 1.330274429 * POWER(@t, 5));
    RETURN CASE WHEN @z >= 0 THEN @cdf ELSE 1.0 - @cdf END;
END;
GO

/* ---------------------------------------------------------------------------
   Two-proportion z-test (inline table-valued function).
   Input : sessions (n) and successes (x) for the control and the variant.
   Output: both rates, absolute and relative difference, 95% confidence
           interval of the difference, z statistic and two-sided p-value.
   Use   : CROSS APPLY rpt.fn_two_proportion_ztest(n_c, x_c, n_v, x_v)
--------------------------------------------------------------------------- */
CREATE OR ALTER FUNCTION rpt.fn_two_proportion_ztest
    (@n_control INT, @x_control INT, @n_variant INT, @x_variant INT)
RETURNS TABLE
AS
RETURN
WITH p AS (
    SELECT CAST(@x_control AS FLOAT) / @n_control                           AS p_control,
           CAST(@x_variant AS FLOAT) / @n_variant                           AS p_variant,
           CAST(@x_control + @x_variant AS FLOAT) / (@n_control + @n_variant) AS p_pool
),
z AS (
    SELECT p_control,
           p_variant,
           (p_variant - p_control)
             / NULLIF(SQRT(p_pool * (1 - p_pool) * (1.0 / @n_control + 1.0 / @n_variant)), 0) AS z_score,
           SQRT(p_control * (1 - p_control) / @n_control
              + p_variant * (1 - p_variant) / @n_variant)                                   AS se_diff
    FROM p
)
SELECT p_control,
       p_variant,
       p_variant - p_control                              AS abs_diff,
       (p_variant - p_control) / NULLIF(p_control, 0)     AS relative_lift,
       (p_variant - p_control) - 1.959964 * se_diff       AS ci95_low,
       (p_variant - p_control) + 1.959964 * se_diff       AS ci95_high,
       z_score,
       2.0 * (1.0 - rpt.fn_normal_cdf(ABS(z_score)))      AS p_value
FROM z;
GO

/* ---------------------------------------------------------------------------
   rpt.vw_session_summary
--------------------------------------------------------------------------- */
CREATE OR ALTER VIEW rpt.vw_session_summary
AS
WITH pv AS (
    SELECT p.website_session_id,
           COUNT(*)                                                            AS pageviews,
           MAX(CASE WHEN g.page_type = 'landing'        THEN p.pageview_url END) AS landing_page,
           MAX(CASE WHEN g.page_type = 'products'       THEN 1 ELSE 0 END)      AS reached_products,
           MAX(CASE WHEN g.page_type = 'product_detail' THEN 1 ELSE 0 END)      AS reached_product_page,
           MAX(CASE WHEN g.page_type = 'cart'           THEN 1 ELSE 0 END)      AS reached_cart,
           MAX(CASE WHEN g.page_type = 'shipping'       THEN 1 ELSE 0 END)      AS reached_shipping,
           MAX(CASE WHEN g.page_type = 'billing'        THEN 1 ELSE 0 END)      AS reached_billing,
           MAX(CASE WHEN g.page_type = 'thank_you'      THEN 1 ELSE 0 END)      AS reached_thank_you,
           MAX(CASE WHEN g.page_type = 'product_detail' THEN g.product_id END)  AS product_viewed_id,
           MAX(CASE WHEN g.page_type = 'billing'        THEN p.pageview_url END) AS billing_page
    FROM mff.website_pageviews p
    JOIN mff.pages g ON g.pageview_url = p.pageview_url
    GROUP BY p.website_session_id
),
refunds AS (
    SELECT order_id, COUNT(*) AS refunded_items, SUM(refund_amount_usd) AS refund_usd
    FROM mff.order_item_refunds
    GROUP BY order_id
)
SELECT
    s.website_session_id,
    s.user_id,
    s.created_at                                                   AS session_start,
    CAST(s.created_at AS DATE)                                     AS session_date,
    DATEFROMPARTS(YEAR(s.created_at), MONTH(s.created_at), 1)      AS session_month,
    CAST(s.is_repeat_session AS INT)                               AS is_repeat_session,
    s.channel_group,
    s.utm_source,
    s.utm_campaign,
    s.utm_content,
    s.device_type,
    s.http_referer,
    pv.landing_page,
    pv.pageviews,
    CASE WHEN pv.pageviews = 1 THEN 1 ELSE 0 END                   AS is_bounce,
    pv.reached_products,
    pv.reached_product_page,
    pv.reached_cart,
    pv.reached_shipping,
    pv.reached_billing,
    pv.reached_thank_you,
    pv.product_viewed_id,
    pr.product_name                                                AS product_viewed,
    pv.billing_page,
    o.order_id,
    CASE WHEN o.order_id IS NOT NULL THEN 1 ELSE 0 END             AS has_order,
    COALESCE(o.items_purchased, 0)                                 AS items_purchased,
    COALESCE(o.price_usd, 0)                                       AS revenue_usd,
    COALESCE(o.cogs_usd, 0)                                        AS cogs_usd,
    COALESCE(o.price_usd - o.cogs_usd, 0)                          AS gross_margin_usd,
    COALESCE(r.refund_usd, 0)                                      AS refund_usd,
    COALESCE(o.price_usd, 0) - COALESCE(r.refund_usd, 0)           AS net_revenue_usd
FROM mff.website_sessions s
JOIN pv                ON pv.website_session_id = s.website_session_id
LEFT JOIN mff.products pr ON pr.product_id = pv.product_viewed_id
LEFT JOIN mff.orders o    ON o.website_session_id = s.website_session_id
LEFT JOIN refunds r       ON r.order_id = o.order_id;
GO

/* ---------------------------------------------------------------------------
   rpt.vw_order_summary
--------------------------------------------------------------------------- */
CREATE OR ALTER VIEW rpt.vw_order_summary
AS
WITH cross_sell AS (                      -- the non-primary item of 2-item orders
    SELECT order_id, MIN(product_id) AS cross_sell_product_id
    FROM mff.order_items
    WHERE is_primary_item = 0
    GROUP BY order_id
),
refunds AS (
    SELECT order_id, COUNT(*) AS refunded_items, SUM(refund_amount_usd) AS refund_usd
    FROM mff.order_item_refunds
    GROUP BY order_id
)
SELECT
    o.order_id,
    o.created_at                                              AS order_ts,
    CAST(o.created_at AS DATE)                                AS order_date,
    DATEFROMPARTS(YEAR(o.created_at), MONTH(o.created_at), 1) AS order_month,
    o.website_session_id,
    o.user_id,
    s.channel_group,
    s.utm_source,
    s.utm_campaign,
    s.device_type,
    CAST(s.is_repeat_session AS INT)                          AS is_repeat_session,
    o.primary_product_id,
    pp.product_name                                           AS primary_product,
    o.items_purchased,
    CASE WHEN o.items_purchased > 1 THEN 1 ELSE 0 END         AS has_cross_sell,
    cs.cross_sell_product_id,
    cp.product_name                                           AS cross_sell_product,
    o.price_usd                                               AS revenue_usd,
    o.cogs_usd,
    o.price_usd - o.cogs_usd                                  AS gross_margin_usd,
    COALESCE(r.refunded_items, 0)                             AS refunded_items,
    COALESCE(r.refund_usd, 0)                                 AS refund_usd,
    o.price_usd - COALESCE(r.refund_usd, 0)                   AS net_revenue_usd,
    CASE WHEN r.order_id IS NOT NULL THEN 1 ELSE 0 END        AS has_refund
FROM mff.orders o
JOIN mff.website_sessions s ON s.website_session_id = o.website_session_id
JOIN mff.products pp        ON pp.product_id = o.primary_product_id
LEFT JOIN cross_sell cs     ON cs.order_id = o.order_id
LEFT JOIN mff.products cp   ON cp.product_id = cs.cross_sell_product_id
LEFT JOIN refunds r         ON r.order_id = o.order_id;
GO

/* ---------------------------------------------------------------------------
   rpt.vw_order_items_enriched
--------------------------------------------------------------------------- */
CREATE OR ALTER VIEW rpt.vw_order_items_enriched
AS
SELECT
    i.order_item_id,
    i.order_id,
    i.created_at                                              AS order_ts,
    DATEFROMPARTS(YEAR(i.created_at), MONTH(i.created_at), 1) AS order_month,
    i.product_id,
    p.product_name,
    CAST(i.is_primary_item AS INT)                            AS is_primary_item,
    o.primary_product_id,
    i.price_usd,
    i.cogs_usd,
    i.price_usd - i.cogs_usd                                  AS gross_margin_usd,
    CASE WHEN r.order_item_id IS NOT NULL THEN 1 ELSE 0 END   AS is_refunded,
    COALESCE(r.refund_amount_usd, 0)                          AS refund_usd,
    r.created_at                                              AS refund_ts,
    s.channel_group,
    s.device_type
FROM mff.order_items i
JOIN mff.products p              ON p.product_id = i.product_id
JOIN mff.orders o                ON o.order_id = i.order_id
JOIN mff.website_sessions s      ON s.website_session_id = o.website_session_id
LEFT JOIN mff.order_item_refunds r ON r.order_item_id = i.order_item_id;
GO

/* ---------------------------------------------------------------------------
   rpt.vw_daily_kpis  (dashboard-ready daily grain)
--------------------------------------------------------------------------- */
CREATE OR ALTER VIEW rpt.vw_daily_kpis
AS
SELECT
    session_date,
    session_month,
    channel_group,
    device_type,
    is_repeat_session,
    COUNT(*)              AS sessions,
    SUM(is_bounce)        AS bounced_sessions,
    SUM(reached_cart)     AS cart_sessions,
    SUM(has_order)        AS orders,
    SUM(items_purchased)  AS items_sold,
    SUM(revenue_usd)      AS revenue_usd,
    SUM(cogs_usd)         AS cogs_usd,
    SUM(gross_margin_usd) AS gross_margin_usd,
    SUM(refund_usd)       AS refund_usd,
    SUM(net_revenue_usd)  AS net_revenue_usd
FROM rpt.vw_session_summary
GROUP BY session_date, session_month, channel_group, device_type, is_repeat_session;
GO

SELECT N'rpt.vw_session_summary' AS view_name, COUNT(*) AS row_count FROM rpt.vw_session_summary
UNION ALL SELECT N'rpt.vw_order_summary',        COUNT(*) FROM rpt.vw_order_summary
UNION ALL SELECT N'rpt.vw_order_items_enriched', COUNT(*) FROM rpt.vw_order_items_enriched
UNION ALL SELECT N'rpt.vw_daily_kpis',           COUNT(*) FROM rpt.vw_daily_kpis;

SELECT z, CAST(rpt.fn_normal_cdf(z) AS DECIMAL(9,6)) AS normal_cdf    -- sanity check: 0.5, 0.975, 0.025
FROM (VALUES (CAST(0 AS FLOAT)), (1.959964), (-1.959964)) AS v(z);
GO
