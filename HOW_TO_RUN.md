# Panduan Menjalankan Proyek (SQL Server + SSMS)

Alurnya sama dengan proyek Olist. Setiap langkah mencantumkan **hasil yang seharusnya muncul**, jadi kamu langsung tahu kalau ada yang salah.

Total waktu: sekitar 15 menit. Proses memuat data (1,7 juta baris) sekitar 1–2 menit.

---

## Langkah 0 — Prasyarat

- SQL Server 2017 atau lebih baru. SQL Server 2025 Express yang sudah terpasang di laptopmu bisa dipakai.
- SSMS.

---

## Langkah 1 — Salin file CSV ke `C:\mff_data\`

Service SQL Server tidak bisa membaca folder Downloads, sama seperti di proyek Olist. Buka PowerShell (klik kanan Start → *Terminal*), lalu jalankan:

```powershell
New-Item -ItemType Directory -Force C:\mff_data
Copy-Item "C:\Users\ASUS\Downloads\Mini Project\SQL\Maven+Fuzzy+Factory\*.csv" C:\mff_data\
Get-ChildItem C:\mff_data
```

Hasil yang benar: ada **7 file** di `C:\mff_data`. Enam di antaranya file data, dan satu lagi `maven_fuzzy_factory_data_dictionary.csv`. File kamus data ini tidak dimuat, tapi tidak masalah ikut tersalin.

---

## Langkah 2 — Jalankan script secara berurutan

Untuk setiap file: tekan **Ctrl+O**, pilih file dari folder `fuzzy-factory-funnel-sql\sql\`, tekan **F5**, lalu cek tab **Results** dan **Messages**.

### `00_create_database.sql`
Hasilnya satu baris: `database_name = FuzzyFactory`, dan `project_schemas` berisi `mff, rpt, stg`.

### `01_create_staging_tables.sql`
Hasilnya 6 tabel `stg`.

### `02_load_staging.sql`
Semua baris harus berstatus **`OK`**:

| file | expected_rows |
|---|---:|
| products.csv | 4 |
| website_sessions.csv | 472,871 |
| website_pageviews.csv | 1,188,124 |
| orders.csv | 32,313 |
| order_items.csv | 40,025 |
| order_item_refunds.csv | 1,731 |

### `03_create_clean_tables.sql`
Hasilnya 7 tabel `mff`. Jumlah foreign key: `pages` 1, `website_pageviews` 2, `orders` 2, `order_items` 2, `order_item_refunds` 2, sedangkan `products` dan `website_sessions` 0.

### `04_transform_load.sql`
Di tab Messages harus muncul *Transform & load finished successfully.* Di tab Results:

| table_name | row_count |
|---|---:|
| mff.products | 4 |
| mff.pages | 16 |
| mff.website_sessions | 472,871 |
| mff.website_pageviews | 1,188,124 |
| mff.orders | 32,313 |
| mff.order_items | 40,025 |
| mff.order_item_refunds | 1,731 |

### `05_data_quality_checks.sql`
- Tabel 1 (L01–L10): semua **PASS**.
- Tabel 2: K01–K07, T01–T05, dan F01–F04 semua **PASS**. Baris I01–I05 berstatus INFO, dengan I01 = 83,328.
- Tabel 3: 37 bulan, dari 2012-03 sampai 2015-03.

### `06_create_views.sql`

| view_name | row_count |
|---|---:|
| rpt.vw_session_summary | 472,871 |
| rpt.vw_order_summary | 32,313 |
| rpt.vw_order_items_enriched | 40,025 |
| rpt.vw_daily_kpis | 14,420 |

Tabel kedua adalah cek fungsi statistik. Nilai `normal_cdf`-nya harus **0.500000, 0.975000, 0.025000**.

---

## Langkah 3 — Analisis (`07` sampai `10`)

Blok satu query (mulai dari komentar `Q1.` sampai sebelum `GO`), lalu tekan F5. Kamu juga bisa menekan F5 tanpa memblok apa pun untuk menjalankan semua query di file sekaligus. Setiap query membaca 1,2 juta pageview, jadi wajar kalau butuh beberapa detik.

**Titik cek:**

| Query | Yang dicek | Nilai yang benar |
|---|---|---|
| Q1 | sessions / orders / conversion_rate_pct | 472871 / 32313 / 6.83 |
| Q1 | revenue_usd / avg_order_value_usd | 1938509.75 / 59.99 |
| Q2 | conversion 2012-04 dan 2015-02 | 2.65 dan 8.69 |
| Q4 | paid_nonbrand: sessions / session_share_pct | 337615 / 71.40 |
| Q9 | bounce rate: control / variant / p_value | 58.63 / 53.00 / 0.000100 |
| Q10 | control_rate_pct / variant_rate_pct | 45.10 / 62.10 |
| Q11 | conversion rate: control / variant / p_value | 8.88 / 7.54 / 0.000845 |
| Q12 | The Original Mr. Fuzzy: revenue_usd | 1211057.74 |
| Q14 | The Original Mr. Fuzzy: cross_sell_rate_pct | 38.27 |
| Q19 | avg_days / median_days | 34.8 / 35.0 |

Di Q10, nilai `p_value` tampil sebagai `0.000000`. Artinya p-value lebih kecil dari 0.0000005, jadi sangat signifikan.

**Membaca hasil uji A/B (Q9–Q11):**
- `control_rate_pct` dan `variant_rate_pct` adalah persentase di kedua halaman.
- `diff_pct_points` adalah selisihnya dalam poin persen, dan `relative_change_pct` adalah perubahan relatifnya.
- `ci95_low` dan `ci95_high` adalah selang kepercayaan 95% untuk selisih itu. Kalau rentangnya tidak melewati 0, selisihnya nyata.
- `p_value` di bawah 0.05 berarti hasilnya signifikan secara statistik.

---

## Langkah 4 — Unggah ke GitHub

Caranya sama seperti repo Olist:
1. Buat repo baru `fuzzy-factory-funnel-sql` (Public, tanpa README).
2. Unggah isi folder `fuzzy-factory-funnel-sql`. File `.gitignore` sering tidak ikut terunggah lewat web, jadi buat ulang dengan **Add file → Create new file**.
3. Pastikan tidak ada file CSV yang ikut terunggah.
4. Tambahkan email dan LinkedIn di baris **Author** README, lalu isi bagian **About** dan **Topics**, misalnya `sql`, `sql-server`, `t-sql`, `ab-testing`, `marketing-analytics`, `conversion-funnel`, `data-analyst`.

---

## Troubleshooting

**`Operating system error code 5 (Access is denied)`**
File CSV-nya belum ada di `C:\mff_data`, atau service SQL Server tidak punya izin baca. Beri izin **Read** pada folder itu untuk akun `NT Service\MSSQL$SQLEXPRESS07`, lewat *Properties → Security → Edit → Add*.

**`ROW MISMATCH` atau `Msg 4879` pada satu file**
Di `02_load_staging.sql`, tukar nilai row terminator file itu (`'0x0a'` ↔ `'0x0d0a'`), lalu jalankan ulang script 02.

**Error `Unknown pageview_url found` di script 04**
Ada URL halaman yang tidak dikenal. Ini hanya terjadi kalau file `website_pageviews.csv` berbeda dari versi asli Maven.

**Tanda ❌ merah di editor**
Itu peringatan IntelliSense, bukan error. Tekan **Ctrl+Shift+R** untuk menghilangkannya.

**`Invalid object name 'rpt.vw_session_summary'`**
Script 06 belum dijalankan, atau terhapus karena script 03 dijalankan ulang. Jalankan script 06 lagi.

**Mengulang dari awal:**
```sql
USE master;
ALTER DATABASE FuzzyFactory SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE FuzzyFactory;
```
