# Web Marketing & Conversion Funnel Analysis with SQL Server (Maven Fuzzy Factory)

End-to-end SQL project on **472,871 website sessions, 1.19 million pageviews and 32,313 orders** of Maven Fuzzy Factory, an online teddy-bear retailer (March 2012 – March 2015).
The project answers the questions a marketing and e-commerce analyst works on every week: which channels bring valuable traffic, where visitors drop out of the funnel, whether page tests really won, and which products and cross-sells drive revenue. All of it is done in **T-SQL**, including the **A/B test statistics** (two-proportion z-test with p-values and confidence intervals).

**Author:** Faza Al-Farabi, Statistics, Universitas Syiah Kuala · fazaalfarabi2207@gmail.com · [LinkedIn](https://www.linkedin.com/in/faza-al-farabi-4537a4393)

**Tools:** Microsoft SQL Server 2017+ · SQL Server Management Studio (SSMS) · T-SQL · Apache ECharts (dashboard)

---

## Interactive dashboard

**[Open the live dashboard →](https://fazaalfarabi2207-droid.github.io/fuzzy-factory-funnel-sql/)**

[![Fuzzy Factory dashboard](images/dashboard/dashboard_traffic.png)](https://fazaalfarabi2207-droid.github.io/fuzzy-factory-funnel-sql/)

Three pages built on the project's reporting views: **Traffic & revenue** (sessions by channel, conversion by channel and device, revenue per session, weekday × hour heatmap), **Funnel & A/B tests** (funnel by device, step click-through, a forest plot of every test effect with its 95% confidence interval, landing-page rollout) and **Products** (revenue by product, product scorecard, monthly refund rate, cross-sell matrix). Filter by period, channel and device, switch any card between chart and table, and use light or dark mode. Every card subtitle is recalculated for the current filter.

<details>
<summary>More screenshots</summary>

![Funnel & A/B tests](images/dashboard/dashboard_funnel.png)

![Products](images/dashboard/dashboard_products.png)

![Dark mode](images/dashboard/dashboard_traffic_dark.png)

</details>

The dashboard is a static page in [`docs/`](docs/index.html) (HTML, CSS and [Apache ECharts](https://echarts.apache.org/)), published with GitHub Pages. Its data file holds pre-aggregated tables built with the same definitions as the reporting views in `sql/06`, so every headline number matches the SQL analysis.

## Business questions

| Area | Questions answered |
|---|---|
| Traffic & marketing | How fast did traffic and conversion grow? Which channels convert and earn the most per session? Is the business less dependent on paid search? Which source × device segments deserve more budget? |
| Funnel & testing | Which landing page works best? Where do desktop and mobile visitors drop out? Did the three page tests produce real, statistically significant improvements? |
| Products | Which products earn the margin? Did each product launch lift conversion and order value? What gets cross-sold with what? Is there a product quality problem? |
| Visitors & timing | Are returning visitors more valuable? How many come back and how fast? When should customer support be staffed? |

## Key findings

> Figures come from the queries in `sql/07`–`sql/10`. Revenue is gross order value in USD before refunds. Trend queries use the 35 complete months from April 2012 to February 2015.

**1. Conversion more than tripled while traffic grew six-fold.**
Quarterly sessions went from 11,433 (Q2 2012) to **76,373 (Q4 2014)**. Over the same period, session-to-order conversion rose from **3.04% to 7.74%** and revenue per session from **$1.52 to $4.93**. Over the whole period the site generated **$1.94M** revenue at a **62.7% gross margin**.

![Conversion trend](images/conversion_trend.png)

**2. Three page tests, each with a clear, statistically significant result.**
| Test | Metric | Control | Variant | p-value |
|---|---|---:|---:|---:|
| `/home` vs `/lander-1` (Jun–Jul 2012, gsearch non-brand) | bounce rate | 58.63% | **53.00%** | 0.0001 |
| `/billing` vs `/billing-2` (Sep 2012–Jan 2013) | billing → order | 45.10% | **62.10%** | < 0.0001 |
| `/lander-2` vs `/lander-4` (Feb–Apr 2014, desktop non-brand) | conversion | **8.88%** | 7.54% | 0.0008 |

The new billing page raised revenue per billing-page session from **$22.55 to $31.04 (+38%)**. `/lander-4` lost on both bounce and conversion and was retired after the test. The landing page used since August 2014, `/lander-5`, has the best record of any landing page: **36.9% bounce and 10.2% conversion**.

![A/B tests](images/ab_tests.png)

**3. Mobile is the biggest untapped opportunity.**
In 2014, **9.2%** of desktop sessions ended in an order, against only **3.3%** of mobile sessions. Mobile loses the most visitors early: only 48.6% reach the products page (vs 59.7% on desktop) and 69.7% of those open a product (vs 88.1%). In paid search, a mobile session earns about **39%** of the revenue of a desktop session.

![Funnel by device](images/funnel_device.png)

**4. The brand is building itself: free traffic grew from 14% to 35%.**
Paid non-brand search still brings 71% of all sessions. But the share of sessions from paid brand, organic search and direct type-in grew every year, from **13.8% (2012)** to **34.6% (Q1 2015)**. Returning visitors arrive only through these brand and free channels, and they convert better (7.5–8.2% vs 6.7% for new paid non-brand traffic). Paid social (two Socialbook campaigns in 2014) performed worst of any channel: 77.6% bounce and 3.2% conversion.

![Channel mix](images/channel_mix.png)

**5. Products & cross-sell: the small bear sells the big bears.**
The Original Mr. Fuzzy makes **62.5%** of revenue. The Hudson River Mini Bear is a natural add-on: **88%** of its units are sold as a second item, at a 68% margin. Since February 2014, **38%** of Mr. Fuzzy orders include a second product, and the Mini Bear accounts for 57% of those add-ons. Launching the cart cross-sell (Sep 2013) raised average order value from $51.52 to $54.17 without hurting cart-to-shipping clicks (67.0% → 68.4%).

**6. A quality incident hit the flagship product in August–September 2014.**
Mr. Fuzzy's refund rate jumped to **13.8% and 13.3%** in August and September 2014, against a 3–5% norm, and fell back to **2.5%** in October. The Birthday Sugar Panda has the highest refund rate overall (6.0%).

![Refund rate](images/refund_rate.png)

**7. Visitors shop on weekday afternoons.**
Weekdays bring about **760–820 sessions a day** and weekends about **350–370**. The 12:00–17:59 block is the busiest. Of the new visitors in 2014, 15.4% came back, after a median of 35 days.

## Recommendations

1. **Bid down mobile paid search, or fix the mobile experience first.** Mobile sessions earn about a third as much per session. Reduce mobile bids now, and test a mobile-specific product listing and product page, which is where mobile visitors drop off.
2. **Keep testing pages, and judge them with significance tests.** The three tests changed bounce or conversion by 5–17 percentage points. Use the same z-test template (`rpt.fn_two_proportion_ztest`) for every new test, so that no "winner" is shipped on noise.
3. **Invest in brand demand.** Brand and free traffic now makes up a third of sessions, converts better and costs little or nothing. Pause paid social until a test shows it can match the other channels.
4. **Grow cross-sell around the Mini Bear.** It is the most accepted add-on and the highest-margin product. Offer it on every product page and in the cart.
5. **Add a refund-rate alert per product.** A monthly threshold (for example above 8%) would have flagged the August 2014 supplier issue within weeks.

These are descriptive findings. The A/B tests compare traffic split over the same period. Before/after comparisons (product launches, cross-sell) can be affected by seasonality.

---

## Data model

```mermaid
erDiagram
    WEBSITE_SESSIONS ||--|{ WEBSITE_PAGEVIEWS : "contains"
    PAGES ||--o{ WEBSITE_PAGEVIEWS : "classifies"
    WEBSITE_SESSIONS ||--o| ORDERS : "converts to"
    ORDERS ||--|{ ORDER_ITEMS : "contains"
    PRODUCTS ||--o{ ORDER_ITEMS : "sold as"
    PRODUCTS ||--o{ ORDERS : "primary product"
    PRODUCTS |o--o{ PAGES : "product page"
    ORDER_ITEMS ||--o| ORDER_ITEM_REFUNDS : "refunded by"

    WEBSITE_SESSIONS {
        int website_session_id PK
        datetime2 created_at
        int user_id
        bit is_repeat_session
        varchar utm_source
        varchar utm_campaign
        varchar device_type
        varchar channel_group "persisted computed"
    }
    WEBSITE_PAGEVIEWS {
        int website_pageview_id PK
        int website_session_id FK
        varchar pageview_url FK
        datetime2 created_at
    }
    PAGES {
        varchar pageview_url PK
        varchar page_type
        tinyint funnel_step
        tinyint product_id FK
    }
    ORDERS {
        int order_id PK
        int website_session_id FK
        tinyint primary_product_id FK
        tinyint items_purchased
        decimal price_usd
        decimal cogs_usd
    }
    ORDER_ITEMS {
        int order_item_id PK
        int order_id FK
        tinyint product_id FK
        bit is_primary_item
        decimal price_usd
        decimal cogs_usd
    }
    ORDER_ITEM_REFUNDS {
        int order_item_refund_id PK
        int order_item_id FK
        int order_id FK
        decimal refund_amount_usd
    }
    PRODUCTS {
        tinyint product_id PK
        varchar product_name
        datetime2 launched_at
    }
```

`PAGES` is a small dimension table built by the project. It maps every URL to its page type and funnel step, so funnel logic is written once instead of being repeated in every query. Full column descriptions are in [`docs/data_dictionary.md`](docs/data_dictionary.md).

## Pipeline

| Step | Script | What it does |
|---|---|---|
| 0 | `00_create_database.sql` | Version check, database `FuzzyFactory`, schemas `stg` / `mff` / `rpt` |
| 1 | `01_create_staging_tables.sql` | Text-only staging tables that mirror each CSV |
| 2 | `02_load_staging.sql` | `BULK INSERT` of 6 files (1.7M rows) with a row-count check per file |
| 3 | `03_create_clean_tables.sql` | Typed tables, PK/FK/UNIQUE/CHECK constraints, a persisted computed channel column, indexes |
| 4 | `04_transform_load.sql` | Cleaning + type conversion in one transaction, page dimension built from the data |
| 5 | `05_data_quality_checks.sql` | 10 reconciliation checks, 16 integrity/logic checks, 5 descriptive counts |
| 6 | `06_create_views.sql` | Session, order, item and daily KPI views, plus two statistics functions |
| 7–10 | `07`–`10_analysis_*.sql` | 20 business questions |

## Data quality highlights

The dataset reconciles perfectly: all **1.73 million rows** load, revenue matches to the cent, and **all 16 integrity and logic checks pass**. These checks cover item totals vs order totals, refunds vs item prices, timestamps, strictly sequential funnel paths, and the repeat-session flag. One cleaning issue was handled: marketing tags were stored as the literal text `'NULL'` (83,328 sessions) and are now real NULLs, so untagged traffic can be classified as organic search or direct type-in. Full report: [`docs/data_quality_report.md`](docs/data_quality_report.md)

## SQL techniques demonstrated

| Technique | Where |
|---|---|
| Staging → clean ELT, `BULK INSERT`, dynamic SQL, `TRY…CATCH`, `THROW`, transactions | 02, 04 |
| PK / FK / UNIQUE / CHECK constraints, **persisted computed column**, covering indexes | 03 |
| Building a dimension table from data (URL → page type → funnel step) | 04 |
| Session-level funnel flags with conditional aggregation | 06 |
| **Scalar UDF** (normal CDF) and **inline table-valued function** (two-proportion z-test) | 06 |
| `CROSS APPLY` a function, `CROSS APPLY (VALUES …)` to unpivot | 08 |
| Window functions: `LAG`, `LEAD`, `FIRST_VALUE`, `ROW_NUMBER`, moving averages, `SUM() OVER (PARTITION BY …)` | 07–10 |
| `PERCENTILE_CONT` median, data-driven test windows, before/after windows with `DATEADD` | 08–10 |
| Pivot with conditional aggregation, language-independent weekday logic | 07, 09, 10 |

## Dashboard-ready views

The views in `rpt` are designed to be connected directly to Power BI or Tableau:

| View | Grain | Use |
|---|---|---|
| `rpt.vw_daily_kpis` | day × channel × device × new/repeat | KPI cards, trends, channel and device slicers |
| `rpt.vw_session_summary` | one row per session | funnel and landing-page analysis |
| `rpt.vw_order_summary` | one row per order | product, cross-sell and refund analysis |
| `rpt.vw_order_items_enriched` | one row per item | product margin and refund rate |

## Repository structure

```
fuzzy-factory-funnel-sql/
├── README.md
├── HOW_TO_RUN.md              step-by-step guide (Bahasa Indonesia)
├── sql/                       00 → 10, run in order
├── docs/
│   ├── index.html             interactive dashboard (GitHub Pages)
│   ├── assets/                dashboard code, styles and pre-aggregated data
│   ├── preview.png            link-preview image
│   ├── data_dictionary.md
│   └── data_quality_report.md
├── images/                    charts used in this README (dashboard/ = dashboard screenshots)
└── data/README.md             where to download the CSV files (not committed)
```

## How to run

1. Download the dataset: [Maven Analytics – Toy Store E-Commerce Database](https://mavenanalytics.io/data-playground/toy-store-e-commerce-database).
2. Copy the 6 data CSV files to `C:\mff_data\`, or edit `@DataPath` in `sql/02_load_staging.sql`.
3. Run the scripts in SSMS in order from `00` to `10`.

Details, expected results for every step and troubleshooting are in [`HOW_TO_RUN.md`](HOW_TO_RUN.md).

## Dataset

*Toy Store E-Commerce Database (Maven Fuzzy Factory)*, a free sample dataset from the Maven Analytics Data Playground, used here for learning and portfolio purposes. The company and its data are fictional. The CSV files are not included in this repository.
