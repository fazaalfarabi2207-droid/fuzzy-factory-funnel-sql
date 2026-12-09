# Data quality report

Produced by `sql/05_data_quality_checks.sql` on the original Maven files.

## 1. Load reconciliation — all PASS

| Check | Staging | Clean |
|---|---:|---:|
| products | 4 | 4 |
| website_sessions | 472,871 | 472,871 |
| website_pageviews | 1,188,124 | 1,188,124 |
| orders | 32,313 | 32,313 |
| order_items | 40,025 | 40,025 |
| order_item_refunds | 1,731 | 1,731 |
| tagged `utm_source` values | 389,543 | 389,543 |
| tagged `http_referer` values | 432,954 | 432,954 |
| distinct URLs vs `mff.pages` rows | 16 | 16 |
| total revenue in cents | 193,850,975 | 193,850,975 |

## 2. Integrity and logic checks — all PASS (expected 0, found 0)

| ID | Check |
|---|---|
| K01 | Order totals (price, cost, item count) equal the sum of their items |
| K02 | Every order has exactly one primary item |
| K03 | `primary_product_id` matches the primary item |
| K04 | Order user equals the session user |
| K05 | Refund amount equals the refunded item's price |
| K06 | Refund `order_id` matches the item's order |
| K07 | Every session has at least one pageview |
| T01 | No order is placed before its session starts |
| T02 | Session start equals its first pageview time |
| T03 | No refund is issued before the order |
| T04 | No product is sold before its launch date |
| T05 | `is_repeat_session` is 0 exactly on each user's first session |
| F01 | Every order's session reached the thank-you page |
| F02 | Every thank-you pageview has an order |
| F03 | Every session follows the funnel order 1, 2, 3 … without skipping a step |
| F04 | No page is viewed twice in the same session |

## 3. Descriptive counts (INFO)

| ID | Description | Result |
|---|---|---:|
| I01 | Sessions with the literal text `'NULL'` in `utm_source` (stored as NULL) | 83,328 |
| I02 | Untagged sessions from a search engine → organic search | 43,411 |
| I03 | Untagged sessions without referer → direct type-in | 39,917 |
| I04 | Users with more than one session | 51,270 |
| I05 | Users with more than one order | 591 |

## 4. Cleaning rules (script 04)

| Rule | Description |
|---|---|
| R1 | Remove CR/LF left by line endings, trim spaces, empty string → NULL |
| R2 | The text `'NULL'` in `utm_source`, `utm_campaign`, `utm_content`, `http_referer` → real NULL |
| R3 | Timestamps parsed with ISO style 120 |
| R4 | Money as DECIMAL(10,2) USD, flags as BIT |
| R5 | `products.created_at` renamed to `launched_at` |
| R6 | Page dimension built from the data; an unknown URL stops the load |

## 5. Analysis period and attribution

Sessions run from 2012-03-19 to 2015-03-19. Monthly trends use the **35 complete months from 2012-04 to 2015-02**.
Script 05 counts orders by **order date**. The analysis views attribute an order to the **session start**, so a few orders placed just after midnight on a month's last day move to the other month (for example January 2013: 390 by order date, 391 by session start). Totals are identical.
