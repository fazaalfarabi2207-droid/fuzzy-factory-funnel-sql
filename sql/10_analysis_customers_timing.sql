/* =============================================================================
   Script 10 : Repeat visitors & timing
   -----------------------------------------------------------------------------
   Q17  New vs repeat sessions by channel: value of returning visitors
   Q18  How many users come back? (users first seen in 2014)
   Q19  How long until a user comes back? (users first seen in 2014)
   Q20  When do visitors come? Day of week x time of day (support staffing)
   Run one query at a time: highlight it and press F5.
============================================================================= */

USE FuzzyFactory;
GO

/* ---------------------------------------------------------------------------
   Q17. New vs repeat sessions by channel
   Techniques: GROUP BY two dimensions, share within group with
               SUM() OVER (PARTITION BY ...)
--------------------------------------------------------------------------- */
SELECT
    CASE is_repeat_session WHEN 1 THEN 'repeat' ELSE 'new' END                      AS visitor_type,
    channel_group,
    COUNT(*)                                                                        AS sessions,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY is_repeat_session) AS DECIMAL(5,2)) AS share_within_type_pct,
    CAST(100.0 * AVG(1.0 * has_order) AS DECIMAL(5,2))                              AS conversion_rate_pct,
    CAST(SUM(revenue_usd) / COUNT(*) AS DECIMAL(10,2))                              AS revenue_per_session_usd
FROM rpt.vw_session_summary
GROUP BY is_repeat_session, channel_group
ORDER BY is_repeat_session, sessions DESC;
GO

/* ---------------------------------------------------------------------------
   Q18. How many users come back? (users whose first session was in 2014)
   2014 is used so every user has at least 2.5 months to return before the
   data ends (2015-03-19).
   Techniques: first-session CTE with ROW_NUMBER, bucketing
--------------------------------------------------------------------------- */
WITH ordered AS (
    SELECT user_id, session_start, is_repeat_session,
           ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY session_start, website_session_id) AS session_number
    FROM rpt.vw_session_summary
),
cohort AS (
    SELECT user_id
    FROM ordered
    WHERE session_number = 1
      AND is_repeat_session = 0
      AND session_start >= '2014-01-01' AND session_start < '2015-01-01'
),
per_user AS (
    SELECT c.user_id, COUNT(o.user_id) - 1 AS repeat_sessions
    FROM cohort c
    JOIN ordered o ON o.user_id = c.user_id
    GROUP BY c.user_id
)
SELECT CASE WHEN repeat_sessions >= 3 THEN '3+' ELSE CAST(repeat_sessions AS VARCHAR(2)) END AS repeat_sessions,
       COUNT(*)                                                         AS users,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2))   AS users_pct
FROM per_user
GROUP BY CASE WHEN repeat_sessions >= 3 THEN '3+' ELSE CAST(repeat_sessions AS VARCHAR(2)) END
ORDER BY repeat_sessions;
GO

/* ---------------------------------------------------------------------------
   Q19. Days from first to second session (users first seen in 2014)
   Techniques: LEAD to fetch the next session, PERCENTILE_CONT median
--------------------------------------------------------------------------- */
WITH ordered AS (
    SELECT user_id, session_start, is_repeat_session,
           ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY session_start, website_session_id) AS session_number,
           LEAD(session_start) OVER (PARTITION BY user_id ORDER BY session_start, website_session_id) AS next_session_start
    FROM rpt.vw_session_summary
),
gaps AS (
    SELECT user_id,
           DATEDIFF(DAY, session_start, next_session_start) AS days_to_second_session
    FROM ordered
    WHERE session_number = 1
      AND is_repeat_session = 0
      AND session_start >= '2014-01-01' AND session_start < '2015-01-01'
      AND next_session_start IS NOT NULL
)
SELECT DISTINCT
    COUNT(*)                     OVER ()                                                AS returning_users,
    MIN(days_to_second_session)  OVER ()                                                AS min_days,
    CAST(AVG(1.0 * days_to_second_session) OVER () AS DECIMAL(6,1))                     AS avg_days,
    CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY days_to_second_session) OVER () AS DECIMAL(6,1)) AS median_days,
    MAX(days_to_second_session)  OVER ()                                                AS max_days
FROM gaps;
GO

/* ---------------------------------------------------------------------------
   Q20. When do visitors come? Average sessions per day, by weekday and hour
   block (2014-01-01 .. 2015-02-28), plus conversion by weekday.
   Techniques: language-independent weekday (1900-01-01 was a Monday),
               counting calendar days per weekday, pivot
--------------------------------------------------------------------------- */
WITH s AS (
    SELECT DATEDIFF(DAY, '19000101', session_date) % 7 AS dow,      -- 0 = Monday
           DATEPART(HOUR, session_start)               AS hr,
           has_order
    FROM rpt.vw_session_summary
    WHERE session_start >= '2014-01-01' AND session_start < '2015-03-01'
),
days AS (                                                           -- calendar days per weekday
    SELECT DATEDIFF(DAY, '19000101', session_date) % 7 AS dow, COUNT(DISTINCT session_date) AS n_days
    FROM rpt.vw_session_summary
    WHERE session_start >= '2014-01-01' AND session_start < '2015-03-01'
    GROUP BY DATEDIFF(DAY, '19000101', session_date) % 7
)
SELECT
    s.dow + 1                                                                    AS day_number,
    CHOOSE(s.dow + 1, 'Monday', 'Tuesday', 'Wednesday', 'Thursday',
                      'Friday', 'Saturday', 'Sunday')                            AS day_of_week,
    CAST(1.0 * SUM(CASE WHEN s.hr BETWEEN 0  AND 5  THEN 1 ELSE 0 END) / MAX(d.n_days) AS DECIMAL(7,1)) AS avg_sessions_00_05,
    CAST(1.0 * SUM(CASE WHEN s.hr BETWEEN 6  AND 11 THEN 1 ELSE 0 END) / MAX(d.n_days) AS DECIMAL(7,1)) AS avg_sessions_06_11,
    CAST(1.0 * SUM(CASE WHEN s.hr BETWEEN 12 AND 17 THEN 1 ELSE 0 END) / MAX(d.n_days) AS DECIMAL(7,1)) AS avg_sessions_12_17,
    CAST(1.0 * SUM(CASE WHEN s.hr BETWEEN 18 AND 23 THEN 1 ELSE 0 END) / MAX(d.n_days) AS DECIMAL(7,1)) AS avg_sessions_18_23,
    CAST(1.0 * COUNT(*) / MAX(d.n_days) AS DECIMAL(7,1))                         AS avg_sessions_per_day,
    CAST(100.0 * AVG(1.0 * s.has_order) AS DECIMAL(5,2))                         AS conversion_rate_pct
FROM s
JOIN days d ON d.dow = s.dow
GROUP BY s.dow
ORDER BY s.dow;
GO
