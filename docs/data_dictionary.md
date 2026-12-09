# Data dictionary

Database `FuzzyFactory`, schema `mff` (clean tables) and `rpt` (views and functions).
Row counts are after loading the original Maven files. Money is in USD.

## mff.website_sessions  (`website_sessions.csv`, 472,871 rows)
One row per website visit.

| Column | Type | Description |
|---|---|---|
| website_session_id | INT PK | Session identifier |
| created_at | DATETIME2(0) | Session start (equals the first pageview time) |
| user_id | INT | Visitor (cookie) identifier, 394,318 distinct |
| is_repeat_session | BIT | 1 when the visitor had an earlier session |
| utm_source | VARCHAR(20) | gsearch, bsearch, socialbook; NULL when untagged |
| utm_campaign | VARCHAR(20) | nonbrand, brand, pilot, desktop_targeted; NULL when untagged |
| utm_content | VARCHAR(20) | Ad variant (g_ad_1, b_ad_2, social_ad_1, ...) |
| device_type | VARCHAR(10) | desktop or mobile |
| http_referer | VARCHAR(50) | Referring site; NULL for direct type-in |
| channel_group | VARCHAR(20), persisted computed | paid_nonbrand, paid_brand, paid_social, organic_search, direct_type_in |

## mff.website_pageviews  (`website_pageviews.csv`, 1,188,124 rows)

| Column | Type | Description |
|---|---|---|
| website_pageview_id | INT PK | Pageview identifier (increases with time inside a session) |
| created_at | DATETIME2(0) | Pageview timestamp |
| website_session_id | INT FK | Session |
| pageview_url | VARCHAR(50) FK | Page path, one of 16 URLs in `mff.pages` |

## mff.pages  (built in script 04, 16 rows)

| Column | Type | Description |
|---|---|---|
| pageview_url | VARCHAR(50) PK | /home, /lander-1 … /lander-5, /products, 4 product pages, /cart, /shipping, /billing, /billing-2, /thank-you-for-your-order |
| page_type | VARCHAR(20) | landing, products, product_detail, cart, shipping, billing, thank_you |
| funnel_step | TINYINT | 1 (landing) … 7 (thank you) |
| product_id | TINYINT FK | Product shown on a product page; NULL for other pages |

## mff.orders  (`orders.csv`, 32,313 rows)

| Column | Type | Description |
|---|---|---|
| order_id | INT PK | Order |
| created_at | DATETIME2(0) | Order timestamp |
| website_session_id | INT FK, UNIQUE | Session that placed the order (one order per session) |
| user_id | INT | Visitor |
| primary_product_id | TINYINT FK | Product added to the cart first |
| items_purchased | TINYINT | 1 or 2 |
| price_usd | DECIMAL(10,2) | Order revenue |
| cogs_usd | DECIMAL(10,2) | Cost of goods sold |

## mff.order_items  (`order_items.csv`, 40,025 rows)

| Column | Type | Description |
|---|---|---|
| order_item_id | INT PK | Item |
| created_at | DATETIME2(0) | Same as the order timestamp |
| order_id | INT FK | Order |
| product_id | TINYINT FK | Product |
| is_primary_item | BIT | 1 = primary item, 0 = cross-sold item |
| price_usd | DECIMAL(10,2) | Item price |
| cogs_usd | DECIMAL(10,2) | Item cost |

## mff.order_item_refunds  (`order_item_refunds.csv`, 1,731 rows)

| Column | Type | Description |
|---|---|---|
| order_item_refund_id | INT PK | Refund |
| created_at | DATETIME2(0) | Refund timestamp (2–16 days after the order) |
| order_item_id | INT FK, UNIQUE | Refunded item (refunded at most once) |
| order_id | INT FK | Order of the item |
| refund_amount_usd | DECIMAL(10,2) | Always equals the item price |

## mff.products  (`products.csv`, 4 rows)

| product_id | product_name | launched_at |
|---|---|---|
| 1 | The Original Mr. Fuzzy | 2012-03-19 |
| 2 | The Forever Love Bear | 2013-01-06 |
| 3 | The Birthday Sugar Panda | 2013-12-12 |
| 4 | The Hudson River Mini bear | 2014-02-05 |

---

## rpt.vw_session_summary (one row per session)

| Column | Description |
|---|---|
| session_start, session_date, session_month | Session timestamp, date and first day of its month |
| user_id, is_repeat_session, channel_group, utm_*, device_type, http_referer | Session attributes |
| landing_page | First page of the session |
| pageviews, is_bounce | Number of pages; bounce = exactly one page |
| reached_products, reached_product_page, reached_cart, reached_shipping, reached_billing, reached_thank_you | 1 when the session viewed that step |
| product_viewed_id, product_viewed | Product page viewed (NULL if none) |
| billing_page | /billing or /billing-2 when the session reached billing |
| order_id, has_order, items_purchased | Order of the session, if any |
| revenue_usd, cogs_usd, gross_margin_usd, refund_usd, net_revenue_usd | 0 when there is no order |

## rpt.vw_order_summary (one row per order)
Order timestamp/date/month, session channel, device and repeat flag, primary product, cross-sold product, revenue, cost, margin, refunded items, refund amount, net revenue.

## rpt.vw_order_items_enriched (one row per item)
Item with product name, primary flag, the order's primary product, margin, refund flag, refund amount and refund timestamp, plus the session channel and device.

## rpt.vw_daily_kpis (one row per day × channel × device × new/repeat, 14,420 rows)
sessions, bounced_sessions, cart_sessions, orders, items_sold, revenue_usd, cogs_usd, gross_margin_usd, refund_usd, net_revenue_usd. Use this view for dashboard KPI cards and trends.

## Functions

| Function | Returns | Description |
|---|---|---|
| `rpt.fn_normal_cdf(@z)` | FLOAT | Standard normal cumulative probability Φ(z), Abramowitz & Stegun 26.2.17 (error < 7.5e-8) |
| `rpt.fn_two_proportion_ztest(@n_control, @x_control, @n_variant, @x_variant)` | table | Both rates, absolute and relative difference, 95% CI of the difference, z statistic, two-sided p-value |
