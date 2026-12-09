# Data

The CSV files are **not** stored in this repository (about 103 MB; `website_pageviews.csv` alone is 57 MB).

Download: [Maven Analytics – Toy Store E-Commerce Database](https://mavenanalytics.io/data-playground/toy-store-e-commerce-database)

The project loads these 6 files, with their original names:

| File | Rows |
|---|---:|
| website_sessions.csv | 472,871 |
| website_pageviews.csv | 1,188,124 |
| orders.csv | 32,313 |
| order_items.csv | 40,025 |
| order_item_refunds.csv | 1,731 |
| products.csv | 4 |

`maven_fuzzy_factory_data_dictionary.csv` is documentation only and is not loaded.

Put the files in a folder the SQL Server service can read (default `C:\mff_data\`), and set `@DataPath` in `sql/02_load_staging.sql` if you use another folder.
