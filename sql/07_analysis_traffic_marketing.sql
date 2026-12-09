/* =============================================================================
   Script 07 : Traffic & marketing channel analysis
   -----------------------------------------------------------------------------
   Q1  Business KPIs at a glance
   Q2  Monthly trend: sessions, orders, conversion, revenue per session
   Q3  Quarterly growth & efficiency (the growth story)
   Q4  Channel performance
   Q5  Channel mix by year: is the business less dependent on paid search?
   Q6  Paid search by source x device (bid optimisation)
   Currency: USD. Trend queries use the 35 complete months 2012-04 .. 2015-02.
   Run one query at a time: highlight it and press F5.
============================================================================= */

USE FuzzyFactory;
GO

/* ---------------------------------------------------------------------------
   Q1. Business KPIs at a glance (whole period)
   Techniques: aggregation over a session-level view, ratio KPIs
--------------------------------------------------------------------------- */
SELECT
    COUNT(*)                                                      AS sessions,
    COUNT(DISTINCT user_id)                                       AS users,
    SUM(has_order)                                                AS orders,
    CAST(100.0 * SUM(has_order) / COUNT(*) AS DECIMAL(5,2))       AS conversion_rate_pct,
    CAST(100.0 * SUM(is_bounce) / COUNT(*) AS DECIMAL(5,2))       AS bounce_rate_pct,
    SUM(revenue_usd)                                              AS revenue_usd,
    SUM(gross_margin_usd)                                         AS gross_margin_usd,
    CAST(100.0 * SUM(gross_margin_usd) / SUM(revenue_usd) AS DECIMAL(5,2)) AS gross_margin_pct,
    CAST(SUM(revenue_usd) / SUM(has_order) AS DECIMAL(10,2))      AS avg_order_value_usd,
    CAST(SUM(revenue_usd) / COUNT(*) AS DECIMAL(10,2))            AS revenue_per_session_usd,
    SUM(refund_usd)                                               AS refunds_usd,
    CAST(100.0 * SUM(refund_usd) / SUM(revenue_usd) AS DECIMAL(5,2)) AS refund_pct_of_revenue,
    MIN(session_date)                                             AS first_day,
    MAX(session_date)                                             AS last_day
FROM rpt.vw_session_summary;
GO

/* ---------------------------------------------------------------------------
   Q2. Monthly trend (2012-04 .. 2015-02)
   Techniques: CTE, LAG for month-over-month, moving average window frame
--------------------------------------------------------------------------- */
WITH m AS (
    SELECT session_month,
           COUNT(*)         AS sessions,
           SUM(has_order)   AS orders,
           SUM(revenue_usd) AS revenue_usd
    FROM rpt.vw_session_summary
    WHERE session_month BETWEEN '2012-04-01' AND '2015-02-01'
    GROUP BY session_month
)
SELECT
    CONVERT(CHAR(7), session_month, 120)                                   AS [month],
    sessions,
    orders,
    CAST(100.0 * orders / sessions AS DECIMAL(5,2))                        AS conversion_rate_pct,
    revenue_usd,
    CAST(revenue_usd / sessions AS DECIMAL(10,2))                          AS revenue_per_session_usd,
    CAST(100.0 * (sessions - LAG(sessions) OVER (ORDER BY session_month))
         / LAG(sessions) OVER (ORDER BY session_month) AS DECIMAL(7,2))    AS sessions_mom_pct,
    CAST(AVG(1.0 * orders) OVER (ORDER BY session_month
                                 ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS DECIMAL(10,1)) AS orders_3m_moving_avg
FROM m
ORDER BY session_month;
GO

/* ---------------------------------------------------------------------------
   Q3. Quarterly growth & efficiency
   Partial quarters (2012-Q1 starts 19 March, 2015-Q1 ends 19 March) are
   flagged; compare rates, not volumes, for those two quarters.
   Techniques: DATEPART(QUARTER), CONCAT labels, ratio KPIs
--------------------------------------------------------------------------- */
SELECT
    CONCAT(YEAR(session_start), '-Q', DATEPART(QUARTER, session_start))   AS [quarter],
    CASE WHEN MIN(session_date) > DATEFROMPARTS(YEAR(MIN(session_date)), (DATEPART(QUARTER, MIN(session_date)) - 1) * 3 + 1, 1)
           OR MAX(session_date) < EOMONTH(DATEFROMPARTS(YEAR(MAX(session_date)), DATEPART(QUARTER, MAX(session_date)) * 3, 1))
         THEN 'partial' ELSE 'full' END                                    AS quarter_coverage,
    COUNT(*)                                                               AS sessions,
    SUM(has_order)                                                         AS orders,
    CAST(100.0 * SUM(has_order) / COUNT(*) AS DECIMAL(5,2))                AS conversion_rate_pct,
    CAST(SUM(revenue_usd) / NULLIF(SUM(has_order), 0) AS DECIMAL(10,2))    AS avg_order_value_usd,
    CAST(SUM(revenue_usd) / COUNT(*) AS DECIMAL(10,2))                     AS revenue_per_session_usd,
    CAST(SUM(gross_margin_usd) / COUNT(*) AS DECIMAL(10,2))                AS margin_per_session_usd
FROM rpt.vw_session_summary
GROUP BY YEAR(session_start), DATEPART(QUARTER, session_start)
ORDER BY YEAR(session_start), DATEPART(QUARTER, session_start);
GO

/* ---------------------------------------------------------------------------
   Q4. Channel performance
   Techniques: GROUP BY on a persisted computed column, share of total
--------------------------------------------------------------------------- */
SELECT
    channel_group,
    COUNT(*)                                                                 AS sessions,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2))           AS session_share_pct,
    CAST(100.0 * AVG(1.0 * is_bounce) AS DECIMAL(5,2))                       AS bounce_rate_pct,
    SUM(has_order)                                                           AS orders,
    CAST(100.0 * AVG(1.0 * has_order) AS DECIMAL(5,2))                       AS conversion_rate_pct,
    SUM(revenue_usd)                                                         AS revenue_usd,
    CAST(100.0 * SUM(revenue_usd) / SUM(SUM(revenue_usd)) OVER () AS DECIMAL(5,2)) AS revenue_share_pct,
    CAST(SUM(revenue_usd) / COUNT(*) AS DECIMAL(10,2))                       AS revenue_per_session_usd
FROM rpt.vw_session_summary
GROUP BY channel_group
ORDER BY sessions DESC;
GO

/* ---------------------------------------------------------------------------
   Q5. Channel mix by year (share of sessions)
   Free channels = organic search + direct type-in + paid brand (people who
   already know the brand). A growing share means less dependence on paid
   non-brand search.
   Techniques: pivot with conditional aggregation
--------------------------------------------------------------------------- */
SELECT
    YEAR(session_start)                                                                      AS [year],
    COUNT(*)                                                                                 AS sessions,
    CAST(100.0 * SUM(CASE WHEN channel_group = 'paid_nonbrand'  THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS paid_nonbrand_pct,
    CAST(100.0 * SUM(CASE WHEN channel_group = 'paid_brand'     THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS paid_brand_pct,
    CAST(100.0 * SUM(CASE WHEN channel_group = 'organic_search' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS organic_search_pct,
    CAST(100.0 * SUM(CASE WHEN channel_group = 'direct_type_in' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS direct_type_in_pct,
    CAST(100.0 * SUM(CASE WHEN channel_group = 'paid_social'    THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2)) AS paid_social_pct,
    CAST(100.0 * SUM(CASE WHEN channel_group IN ('paid_brand', 'organic_search', 'direct_type_in')
                          THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,2))                      AS brand_and_free_pct
FROM rpt.vw_session_summary
GROUP BY YEAR(session_start)
ORDER BY [year];
GO

/* ---------------------------------------------------------------------------
   Q6. Paid non-brand search by source x device
   Techniques: two-dimensional GROUP BY, ratio to the best segment
--------------------------------------------------------------------------- */
WITH seg AS (
    SELECT utm_source,
           device_type,
           COUNT(*)                         AS sessions,
           SUM(has_order)                   AS orders,
           SUM(revenue_usd)                 AS revenue_usd
    FROM rpt.vw_session_summary
    WHERE channel_group = 'paid_nonbrand'
    GROUP BY utm_source, device_type
)
SELECT utm_source,
       device_type,
       sessions,
       CAST(100.0 * sessions / SUM(sessions) OVER () AS DECIMAL(5,2))            AS share_of_nonbrand_pct,
       orders,
       CAST(100.0 * orders / sessions AS DECIMAL(5,2))                           AS conversion_rate_pct,
       CAST(revenue_usd / sessions AS DECIMAL(10,2))                             AS revenue_per_session_usd,
       CAST(1.0 * (revenue_usd / sessions)
            / MAX(revenue_usd / sessions) OVER () AS DECIMAL(5,2))               AS value_vs_best_segment
FROM seg
ORDER BY utm_source, device_type;
GO
