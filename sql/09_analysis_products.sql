/* =============================================================================
   Script 09 : Product analysis
   -----------------------------------------------------------------------------
   Q12  Product performance: revenue, margin, refunds
   Q13  Product launch impact: 30 days before vs 30 days after each launch
   Q14  Cross-sell matrix: which product is added to which primary product
   Q15  Cart cross-sell launch: 30 days before vs after
   Q16  Monthly refund rate by product (quality control)
   Run one query at a time: highlight it and press F5.
============================================================================= */

USE FuzzyFactory;
GO

/* ---------------------------------------------------------------------------
   Q12. Product performance
   Techniques: item-level aggregation, margin %, share of total
--------------------------------------------------------------------------- */
SELECT
    product_id,
    product_name,
    COUNT(*)                                                                     AS items_sold,
    SUM(is_primary_item)                                                         AS sold_as_primary,
    SUM(1 - is_primary_item)                                                     AS sold_as_cross_sell,
    SUM(price_usd)                                                               AS revenue_usd,
    CAST(100.0 * SUM(price_usd) / SUM(SUM(price_usd)) OVER () AS DECIMAL(5,2))   AS revenue_share_pct,
    SUM(gross_margin_usd)                                                        AS gross_margin_usd,
    CAST(100.0 * SUM(gross_margin_usd) / SUM(price_usd) AS DECIMAL(5,2))         AS gross_margin_pct,
    SUM(is_refunded)                                                             AS items_refunded,
    CAST(100.0 * SUM(is_refunded) / COUNT(*) AS DECIMAL(5,2))                    AS refund_rate_pct
FROM rpt.vw_order_items_enriched
GROUP BY product_id, product_name
ORDER BY product_id;
GO

/* ---------------------------------------------------------------------------
   Q13. Product launch impact (30 days before vs 30 days after each launch)
   Techniques: CROSS JOIN with the products table to build windows,
               conditional labels, side-by-side comparison
--------------------------------------------------------------------------- */
WITH launches AS (
    SELECT product_id, product_name, launched_at
    FROM mff.products
    WHERE product_id > 1                       -- product 1 is the original product
),
windowed AS (
    SELECT l.product_name                                  AS launched_product,
           CAST(l.launched_at AS DATE)                     AS launch_date,
           CASE WHEN s.session_start < l.launched_at THEN '1. 30 days before'
                ELSE '2. 30 days after' END                AS period,
           s.has_order,
           s.revenue_usd,
           s.items_purchased
    FROM launches l
    JOIN rpt.vw_session_summary s
      ON s.session_start >= DATEADD(DAY, -30, l.launched_at)
     AND s.session_start <  DATEADD(DAY,  30, l.launched_at)
)
SELECT launched_product,
       launch_date,
       period,
       COUNT(*)                                                         AS sessions,
       SUM(has_order)                                                   AS orders,
       CAST(100.0 * SUM(has_order) / COUNT(*) AS DECIMAL(5,2))          AS conversion_rate_pct,
       CAST(SUM(revenue_usd) / NULLIF(SUM(has_order), 0) AS DECIMAL(10,2)) AS avg_order_value_usd,
       CAST(1.0 * SUM(items_purchased) / NULLIF(SUM(has_order), 0) AS DECIMAL(5,3)) AS items_per_order,
       CAST(SUM(revenue_usd) / COUNT(*) AS DECIMAL(10,2))               AS revenue_per_session_usd
FROM windowed
GROUP BY launched_product, launch_date, period
ORDER BY launch_date, period;
GO

/* ---------------------------------------------------------------------------
   Q14. Cross-sell matrix (orders since all 4 products were available)
   Techniques: pivot of the cross-sold product by primary product
--------------------------------------------------------------------------- */
WITH since AS (
    SELECT MAX(launched_at) AS all_products_live FROM mff.products
)
SELECT
    o.primary_product,
    COUNT(*)                                                                    AS orders,
    SUM(CASE WHEN o.cross_sell_product_id = 1 THEN 1 ELSE 0 END)                AS x_mr_fuzzy,
    SUM(CASE WHEN o.cross_sell_product_id = 2 THEN 1 ELSE 0 END)                AS x_love_bear,
    SUM(CASE WHEN o.cross_sell_product_id = 3 THEN 1 ELSE 0 END)                AS x_sugar_panda,
    SUM(CASE WHEN o.cross_sell_product_id = 4 THEN 1 ELSE 0 END)                AS x_mini_bear,
    CAST(100.0 * SUM(o.has_cross_sell) / COUNT(*) AS DECIMAL(5,2))              AS cross_sell_rate_pct,
    CAST(100.0 * SUM(CASE WHEN o.cross_sell_product_id = 4 THEN 1 ELSE 0 END)
         / NULLIF(SUM(o.has_cross_sell), 0) AS DECIMAL(5,2))                    AS mini_bear_share_of_cross_sells_pct
FROM rpt.vw_order_summary o
CROSS JOIN since
WHERE o.order_ts >= since.all_products_live
GROUP BY o.primary_product_id, o.primary_product
ORDER BY o.primary_product_id;
GO

/* ---------------------------------------------------------------------------
   Q15. Cart cross-sell launch (30 days before vs after)
   The launch date is the first order with more than one item.
   Population: sessions that reached the cart page.
--------------------------------------------------------------------------- */
WITH launch AS (
    SELECT MIN(order_ts) AS cross_sell_start
    FROM rpt.vw_order_summary
    WHERE items_purchased > 1
),
cart AS (
    SELECT CASE WHEN s.session_start < l.cross_sell_start THEN '1. 30 days before'
                ELSE '2. 30 days after' END AS period,
           s.reached_shipping,
           s.has_order,
           s.items_purchased,
           s.revenue_usd
    FROM rpt.vw_session_summary s
    CROSS JOIN launch l
    WHERE s.reached_cart = 1
      AND s.session_start >= DATEADD(DAY, -30, l.cross_sell_start)
      AND s.session_start <  DATEADD(DAY,  30, l.cross_sell_start)
)
SELECT period,
       (SELECT CAST(cross_sell_start AS DATE) FROM launch)                         AS cross_sell_start,
       COUNT(*)                                                                    AS cart_sessions,
       CAST(100.0 * SUM(reached_shipping) / COUNT(*) AS DECIMAL(5,2))              AS cart_to_shipping_pct,
       SUM(has_order)                                                              AS orders,
       CAST(1.0 * SUM(items_purchased) / NULLIF(SUM(has_order), 0) AS DECIMAL(5,3)) AS items_per_order,
       CAST(SUM(revenue_usd) / NULLIF(SUM(has_order), 0) AS DECIMAL(10,2))         AS avg_order_value_usd,
       CAST(SUM(revenue_usd) / COUNT(*) AS DECIMAL(10,2))                          AS revenue_per_cart_session_usd
FROM cart
GROUP BY period
ORDER BY period;
GO

/* ---------------------------------------------------------------------------
   Q16. Monthly refund rate by product (2012-04 .. 2015-02)
   NULL = product not launched yet.
   Techniques: pivot with conditional aggregation, NULLIF to avoid /0
--------------------------------------------------------------------------- */
SELECT
    CONVERT(CHAR(7), order_month, 120)                                                     AS [month],
    SUM(CASE WHEN product_id = 1 THEN 1 ELSE 0 END)                                       AS mr_fuzzy_items,
    CAST(100.0 * SUM(CASE WHEN product_id = 1 THEN is_refunded ELSE 0 END)
         / NULLIF(SUM(CASE WHEN product_id = 1 THEN 1 ELSE 0 END), 0) AS DECIMAL(5,2))    AS mr_fuzzy_refund_pct,
    CAST(100.0 * SUM(CASE WHEN product_id = 2 THEN is_refunded ELSE 0 END)
         / NULLIF(SUM(CASE WHEN product_id = 2 THEN 1 ELSE 0 END), 0) AS DECIMAL(5,2))    AS love_bear_refund_pct,
    CAST(100.0 * SUM(CASE WHEN product_id = 3 THEN is_refunded ELSE 0 END)
         / NULLIF(SUM(CASE WHEN product_id = 3 THEN 1 ELSE 0 END), 0) AS DECIMAL(5,2))    AS sugar_panda_refund_pct,
    CAST(100.0 * SUM(CASE WHEN product_id = 4 THEN is_refunded ELSE 0 END)
         / NULLIF(SUM(CASE WHEN product_id = 4 THEN 1 ELSE 0 END), 0) AS DECIMAL(5,2))    AS mini_bear_refund_pct,
    CAST(100.0 * SUM(is_refunded) / COUNT(*) AS DECIMAL(5,2))                             AS all_products_refund_pct
FROM rpt.vw_order_items_enriched
WHERE order_month BETWEEN '2012-04-01' AND '2015-02-01'
GROUP BY order_month
ORDER BY order_month;
GO
