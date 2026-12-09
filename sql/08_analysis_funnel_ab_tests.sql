/* =============================================================================
   Script 08 : Website funnel & A/B tests
   -----------------------------------------------------------------------------
   Q7   Landing page performance over the site's history
   Q8   Conversion funnel by device (2014, the latest full year)
   Q9   A/B test 1: /home vs /lander-1   (paid search, bounce & conversion)
   Q10  A/B test 2: /billing vs /billing-2 (checkout conversion)
   Q11  A/B test 3: /lander-2 vs /lander-4 (paid non-brand, desktop)
   A/B tests use a two-proportion z-test (rpt.fn_two_proportion_ztest).
   Test windows are derived from the data: the period in which both pages
   received comparable traffic at the same time.
   Run one query at a time: highlight it and press F5.
============================================================================= */

USE FuzzyFactory;
GO

/* ---------------------------------------------------------------------------
   Q7. Landing page performance
   Techniques: GROUP BY with MIN/MAX dates to show each page's lifetime
--------------------------------------------------------------------------- */
SELECT
    landing_page,
    MIN(session_date)                                          AS first_used,
    MAX(session_date)                                          AS last_used,
    COUNT(*)                                                   AS sessions,
    CAST(100.0 * AVG(1.0 * is_bounce) AS DECIMAL(5,2))         AS bounce_rate_pct,
    CAST(100.0 * AVG(1.0 * reached_products) AS DECIMAL(5,2))  AS clickthrough_to_products_pct,
    CAST(100.0 * AVG(1.0 * has_order) AS DECIMAL(5,2))         AS conversion_rate_pct,
    CAST(SUM(revenue_usd) / COUNT(*) AS DECIMAL(10,2))         AS revenue_per_session_usd
FROM rpt.vw_session_summary
GROUP BY landing_page
ORDER BY first_used;
GO

/* ---------------------------------------------------------------------------
   Q8. Conversion funnel by device (sessions started in 2014)
   Techniques: UNION ALL for a total row, CROSS APPLY (VALUES) to unpivot,
               FIRST_VALUE and LAG for cumulative and step conversion
--------------------------------------------------------------------------- */
WITH f AS (
    SELECT device_type,
           COUNT(*) AS s1, SUM(reached_products) AS s2, SUM(reached_product_page) AS s3,
           SUM(reached_cart) AS s4, SUM(reached_shipping) AS s5, SUM(reached_billing) AS s6,
           SUM(reached_thank_you) AS s7
    FROM rpt.vw_session_summary
    WHERE session_start >= '2014-01-01' AND session_start < '2015-01-01'
    GROUP BY device_type
    UNION ALL
    SELECT 'all devices',
           COUNT(*), SUM(reached_products), SUM(reached_product_page),
           SUM(reached_cart), SUM(reached_shipping), SUM(reached_billing),
           SUM(reached_thank_you)
    FROM rpt.vw_session_summary
    WHERE session_start >= '2014-01-01' AND session_start < '2015-01-01'
),
steps AS (
    SELECT f.device_type, v.step_number, v.step_name, v.sessions_reached
    FROM f
    CROSS APPLY (VALUES (1, '1. landing page', f.s1),
                        (2, '2. products',     f.s2),
                        (3, '3. product page', f.s3),
                        (4, '4. cart',         f.s4),
                        (5, '5. shipping',     f.s5),
                        (6, '6. billing',      f.s6),
                        (7, '7. order placed', f.s7)) AS v (step_number, step_name, sessions_reached)
)
SELECT device_type,
       step_name,
       sessions_reached,
       CAST(100.0 * sessions_reached
            / FIRST_VALUE(sessions_reached) OVER (PARTITION BY device_type ORDER BY step_number) AS DECIMAL(5,2)) AS pct_of_sessions,
       CAST(100.0 * sessions_reached
            / LAG(sessions_reached) OVER (PARTITION BY device_type ORDER BY step_number) AS DECIMAL(5,2))         AS step_conversion_pct
FROM steps
ORDER BY CASE device_type WHEN 'all devices' THEN 0 WHEN 'desktop' THEN 1 ELSE 2 END, step_number;
GO

/* ---------------------------------------------------------------------------
   Q9. A/B test 1: /home (control) vs /lander-1 (variant)
   Traffic: gsearch non-brand. Window: from the first /lander-1 session to the
   last /home session of that traffic (after that, all of it went to /lander-1).
   Primary metric: bounce rate (lower is better). Secondary: conversion rate.
   Techniques: data-driven test window, pivot, CROSS APPLY a table-valued
               function, z-test p-value
--------------------------------------------------------------------------- */
WITH win AS (
    SELECT MIN(session_start) AS test_start
    FROM rpt.vw_session_summary
    WHERE landing_page = '/lander-1'
),
win2 AS (
    SELECT w.test_start,
           (SELECT MAX(s.session_start)
            FROM rpt.vw_session_summary s
            WHERE s.landing_page = '/home'
              AND s.utm_source = 'gsearch' AND s.utm_campaign = 'nonbrand'
              AND s.session_start >= w.test_start) AS test_end
    FROM win w
),
t AS (
    SELECT s.landing_page,
           COUNT(*)         AS sessions,
           SUM(s.is_bounce) AS bounces,
           SUM(s.has_order) AS orders
    FROM rpt.vw_session_summary s
    CROSS JOIN win2 w
    WHERE s.utm_source = 'gsearch' AND s.utm_campaign = 'nonbrand'
      AND s.landing_page IN ('/home', '/lander-1')
      AND s.session_start BETWEEN w.test_start AND w.test_end
    GROUP BY s.landing_page
),
pv AS (
    SELECT MAX(CASE WHEN landing_page = '/home'     THEN sessions END) AS n_control,
           MAX(CASE WHEN landing_page = '/home'     THEN bounces  END) AS bounces_control,
           MAX(CASE WHEN landing_page = '/home'     THEN orders   END) AS orders_control,
           MAX(CASE WHEN landing_page = '/lander-1' THEN sessions END) AS n_variant,
           MAX(CASE WHEN landing_page = '/lander-1' THEN bounces  END) AS bounces_variant,
           MAX(CASE WHEN landing_page = '/lander-1' THEN orders   END) AS orders_variant
    FROM t
)
SELECT
    m.metric,
    CAST(w.test_start AS DATE)                          AS test_start,
    CAST(w.test_end AS DATE)                            AS test_end,
    pv.n_control                                        AS control_sessions,
    pv.n_variant                                        AS variant_sessions,
    CAST(100 * z.p_control AS DECIMAL(6,2))             AS control_rate_pct,
    CAST(100 * z.p_variant AS DECIMAL(6,2))             AS variant_rate_pct,
    CAST(100 * z.abs_diff AS DECIMAL(6,2))              AS diff_pct_points,
    CAST(100 * z.relative_lift AS DECIMAL(7,2))         AS relative_change_pct,
    CAST(100 * z.ci95_low AS DECIMAL(6,2))              AS ci95_low_pct_points,
    CAST(100 * z.ci95_high AS DECIMAL(6,2))             AS ci95_high_pct_points,
    CAST(z.z_score AS DECIMAL(6,2))                     AS z_score,
    CAST(z.p_value AS DECIMAL(8,6))                     AS p_value,
    CASE WHEN z.p_value < 0.05 THEN 'significant (p < 0.05)' ELSE 'not significant' END AS result
FROM pv
CROSS JOIN win2 w
CROSS APPLY (VALUES ('bounce rate (lower is better)', pv.bounces_control, pv.bounces_variant),
                    ('conversion rate',               pv.orders_control,  pv.orders_variant)) AS m (metric, x_control, x_variant)
CROSS APPLY rpt.fn_two_proportion_ztest(pv.n_control, m.x_control, pv.n_variant, m.x_variant) AS z;
GO

/* ---------------------------------------------------------------------------
   Q10. A/B test 2: /billing (control) vs /billing-2 (variant)
   Population: sessions that reached a billing page. Window: from the first
   /billing-2 session to the last /billing session. Metric: billing -> order.
--------------------------------------------------------------------------- */
WITH win AS (
    SELECT MIN(CASE WHEN billing_page = '/billing-2' THEN session_start END) AS test_start,
           MAX(CASE WHEN billing_page = '/billing'   THEN session_start END) AS test_end
    FROM rpt.vw_session_summary
    WHERE reached_billing = 1
),
t AS (
    SELECT s.billing_page,
           COUNT(*)         AS sessions,
           SUM(s.has_order) AS orders,
           SUM(s.revenue_usd) AS revenue_usd
    FROM rpt.vw_session_summary s
    CROSS JOIN win w
    WHERE s.reached_billing = 1
      AND s.session_start BETWEEN w.test_start AND w.test_end
    GROUP BY s.billing_page
),
pv AS (
    SELECT MAX(CASE WHEN billing_page = '/billing'   THEN sessions END)    AS n_control,
           MAX(CASE WHEN billing_page = '/billing'   THEN orders END)      AS orders_control,
           MAX(CASE WHEN billing_page = '/billing'   THEN revenue_usd END) AS revenue_control,
           MAX(CASE WHEN billing_page = '/billing-2' THEN sessions END)    AS n_variant,
           MAX(CASE WHEN billing_page = '/billing-2' THEN orders END)      AS orders_variant,
           MAX(CASE WHEN billing_page = '/billing-2' THEN revenue_usd END) AS revenue_variant
    FROM t
)
SELECT
    'billing page -> order'                             AS metric,
    CAST(w.test_start AS DATE)                          AS test_start,
    CAST(w.test_end AS DATE)                            AS test_end,
    pv.n_control                                        AS control_sessions,
    pv.n_variant                                        AS variant_sessions,
    CAST(100 * z.p_control AS DECIMAL(6,2))             AS control_rate_pct,
    CAST(100 * z.p_variant AS DECIMAL(6,2))             AS variant_rate_pct,
    CAST(100 * z.abs_diff AS DECIMAL(6,2))              AS diff_pct_points,
    CAST(100 * z.relative_lift AS DECIMAL(7,2))         AS relative_change_pct,
    CAST(100 * z.ci95_low AS DECIMAL(6,2))              AS ci95_low_pct_points,
    CAST(100 * z.ci95_high AS DECIMAL(6,2))             AS ci95_high_pct_points,
    CAST(z.z_score AS DECIMAL(6,2))                     AS z_score,
    CAST(z.p_value AS DECIMAL(8,6))                     AS p_value,
    CAST(pv.revenue_control / pv.n_control AS DECIMAL(10,2)) AS control_revenue_per_billing_session,
    CAST(pv.revenue_variant / pv.n_variant AS DECIMAL(10,2)) AS variant_revenue_per_billing_session,
    CASE WHEN z.p_value < 0.05 THEN 'significant (p < 0.05)' ELSE 'not significant' END AS result
FROM pv
CROSS JOIN win w
CROSS APPLY rpt.fn_two_proportion_ztest(pv.n_control, pv.orders_control, pv.n_variant, pv.orders_variant) AS z;
GO

/* ---------------------------------------------------------------------------
   Q11. A/B test 3: /lander-2 (control) vs /lander-4 (variant)
   Traffic: paid non-brand on desktop. Window: lifetime of /lander-4.
--------------------------------------------------------------------------- */
WITH win AS (
    SELECT MIN(session_start) AS test_start, MAX(session_start) AS test_end
    FROM rpt.vw_session_summary
    WHERE landing_page = '/lander-4'
),
t AS (
    SELECT s.landing_page,
           COUNT(*)         AS sessions,
           SUM(s.is_bounce) AS bounces,
           SUM(s.has_order) AS orders
    FROM rpt.vw_session_summary s
    CROSS JOIN win w
    WHERE s.channel_group = 'paid_nonbrand' AND s.device_type = 'desktop'
      AND s.landing_page IN ('/lander-2', '/lander-4')
      AND s.session_start BETWEEN w.test_start AND w.test_end
    GROUP BY s.landing_page
),
pv AS (
    SELECT MAX(CASE WHEN landing_page = '/lander-2' THEN sessions END) AS n_control,
           MAX(CASE WHEN landing_page = '/lander-2' THEN bounces  END) AS bounces_control,
           MAX(CASE WHEN landing_page = '/lander-2' THEN orders   END) AS orders_control,
           MAX(CASE WHEN landing_page = '/lander-4' THEN sessions END) AS n_variant,
           MAX(CASE WHEN landing_page = '/lander-4' THEN bounces  END) AS bounces_variant,
           MAX(CASE WHEN landing_page = '/lander-4' THEN orders   END) AS orders_variant
    FROM t
)
SELECT
    m.metric,
    CAST(w.test_start AS DATE)                          AS test_start,
    CAST(w.test_end AS DATE)                            AS test_end,
    pv.n_control                                        AS control_sessions,
    pv.n_variant                                        AS variant_sessions,
    CAST(100 * z.p_control AS DECIMAL(6,2))             AS control_rate_pct,
    CAST(100 * z.p_variant AS DECIMAL(6,2))             AS variant_rate_pct,
    CAST(100 * z.abs_diff AS DECIMAL(6,2))              AS diff_pct_points,
    CAST(100 * z.relative_lift AS DECIMAL(7,2))         AS relative_change_pct,
    CAST(100 * z.ci95_low AS DECIMAL(6,2))              AS ci95_low_pct_points,
    CAST(100 * z.ci95_high AS DECIMAL(6,2))             AS ci95_high_pct_points,
    CAST(z.z_score AS DECIMAL(6,2))                     AS z_score,
    CAST(z.p_value AS DECIMAL(8,6))                     AS p_value,
    CASE WHEN z.p_value < 0.05 THEN 'significant (p < 0.05)' ELSE 'not significant' END AS result
FROM pv
CROSS JOIN win w
CROSS APPLY (VALUES ('bounce rate (lower is better)', pv.bounces_control, pv.bounces_variant),
                    ('conversion rate',               pv.orders_control,  pv.orders_variant)) AS m (metric, x_control, x_variant)
CROSS APPLY rpt.fn_two_proportion_ztest(pv.n_control, m.x_control, pv.n_variant, m.x_variant) AS z;
GO
