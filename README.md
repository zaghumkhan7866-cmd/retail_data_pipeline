# Retail Data Engineering Pipeline (Amazon S3 + Snowflake + dbt Core)

An end-to-end retail data engineering pipeline built with **Amazon S3**, **Snowflake** (`RETAIL_DB.RAW_ZONE`), and **dbt Core (1.12.7)** to ingest raw retail data, clean and deduplicate records in staging, model star-schema mart tables, validate data quality with automated tests, and support incremental updates and business reporting.

---

## Architecture Overview

1. **Raw Storage (Amazon S3):** Raw retail source data files (`customers`, `products`, `sales`) are staged in Amazon S3.
2. **Warehouse Landing (`RETAIL_DB.RAW_ZONE` in Snowflake):** Source records are loaded into raw tables (`raw_customers`, `raw_products`, `raw_sales`) inside `RETAIL_DB.RAW_ZONE`.
3. **Staging Layer (`stg_*`):** Standardizes column names and types, handles missing/null keys where applicable, and deduplicates records (`stg_customers`, `stg_products`, `stg_sales`).
4. **Mart Layer (`dim_*`, `fact_*`, `agg_*`):** Builds star-schema dimensions (`dim_customer`, `dim_product`), an incremental fact table (`fact_sales`), and a monthly summary table (`agg_monthly_sales`).
5. **Data Quality & Testing:** Automated dbt tests (`9/9` passing) verify uniqueness, non-null constraints, and data integrity.

---

## Why Use a Star Schema?

A **star schema** was chosen for the analytical mart layer because retail reporting relies heavily on aggregations, filtering, and slicing across business entities:

* **Simpler & Faster Analytical Queries:** Joining a central fact table (`fact_sales`) directly to denormalized dimensions (`dim_customer`, `dim_product`) keeps SQL queries straightforward and avoids deep, multi-hop joins.
* **Clear Separation of Measurements & Context:** Quantitative measures (`quantity`, `total_revenue`) live in `fact_sales`, while descriptive attributes (`country`, product details, pricing) live in dimension tables.
* **Predictable Grain & Easy BI/Reporting:** Each table has a clear grain—line-item grain in `fact_sales`, customer grain in `dim_customer`, and product grain in `dim_product`—making aggregations accurate and easy to maintain.
* **Scalable Incremental Updates:** Keeping dimensions separate allows `fact_sales` to run incrementally (`unique_key=['order_id', 'product_id']`) without rewriting dimension tables on every transaction batch.

---

## Models & Why Each Model Was Used

| Model Name | Layer | What It Does | Why It Was Used |
| :--- | :--- | :--- | :--- |
| `stg_customers` | Staging | Cleans and standardizes raw customer records (`raw_customers`) and handles missing/null customer IDs. | Isolates raw source quirks and establishes a consistent customer structure before downstream joins and dimensions. |
| `stg_products` | Staging | Cleans and standardizes raw product records (`raw_products`) including identifiers, descriptions, and pricing fields. | Centralizes product cleaning and type standardization before building `dim_product` and joining to sales. |
| `stg_sales` | Staging | Cleans, casts, and deduplicates raw transaction rows (`raw_sales`) such as order IDs, product IDs, customer IDs, quantities, and order dates. | Prevents duplicate or malformed raw transactions from entering fact tables and distorting revenue metrics. |
| `dim_customer` | Mart (Dimension) | Models customer records at the customer grain for grouping and filtering (such as by country). | Keeps customer attributes clean and separate from transaction rows in a star-schema design. |
| `dim_product` | Mart (Dimension) | Models product records at the product grain with descriptive attributes and unit pricing. | Supports product-level analysis (such as top-selling products) and consistent revenue calculation. |
| `fact_sales` | Mart (Fact) | Incremental fact table (`unique_key=['order_id', 'product_id']`) calculating `total_revenue` (`quantity * unit_price`). | Preserves line-item sales grain while processing only new or updated records incrementally via `MERGE`. |
| `agg_monthly_sales` | Mart (Aggregate) | Aggregates sales metrics by month from `fact_sales`. | Speeds up monthly reporting by pre-aggregating data instead of scanning full line-item history repeatedly. |

---

## Project Structure

```text
retail_data_pipeline/
├── models/
│   └── Staging/
│       ├── marts/
│       │   ├── agg_monthly_sales.sql
│       │   ├── dim_customer.sql
│       │   ├── dim_product.sql
│       │   └── fact_sales.sql
│       ├── schema.yml
│       ├── sources.yml
│       ├── stg_customers.sql
│       ├── stg_products.sql
│       └── stg_sales.sql
├── screenshots/
├── tests/
├── dbt_project.yml
└── README.md
```

---

## How to Run the Pipeline

### 1. Navigate to Project Directory
```powershell
cd D:\SQL\retail_data_pipeline
```

### 2. Run Models & Data Quality Tests
```powershell
dbt run
dbt test
```

### 3. Incremental Build & Refresh Commands (`fact_sales`)
```powershell
# Full refresh build of fact_sales
dbt run --full-refresh --select fact_sales

# Incremental MERGE run for new / updated records
dbt run --select fact_sales
```

---

## Business Reporting Queries

### 1. Total Sales Revenue
```sql
SELECT
    SUM(total_revenue) AS total_sales_revenue
FROM RETAIL_DB.RAW_ZONE.fact_sales;
```

### 2. Top 5 Selling Products
```sql
SELECT
    f.product_id,
    p.description AS product_name,
    SUM(f.quantity) AS total_units_sold,
    SUM(f.total_revenue) AS total_revenue
FROM RETAIL_DB.RAW_ZONE.fact_sales f
LEFT JOIN RETAIL_DB.RAW_ZONE.dim_product p
    ON f.product_id = p.product_id
GROUP BY 1, 2
ORDER BY total_revenue DESC
LIMIT 5;
```

### 3. Country with Highest Revenue
```sql
SELECT
    c.country,
    SUM(f.total_revenue) AS total_revenue
FROM RETAIL_DB.RAW_ZONE.fact_sales f
LEFT JOIN RETAIL_DB.RAW_ZONE.dim_customer c
    ON f.customer_id = c.customer_id
GROUP BY 1
ORDER BY total_revenue DESC
LIMIT 1;
```

### 4. Monthly Sales Totals
```sql
SELECT *
FROM RETAIL_DB.RAW_ZONE.agg_monthly_sales
ORDER BY 1;
```

### 5. Unique Purchasing Customers
```sql
SELECT
    COUNT(DISTINCT customer_id) AS unique_purchasing_customers
FROM RETAIL_DB.RAW_ZONE.fact_sales
WHERE customer_id IS NOT NULL;
```

---

## Incremental Processing (`fact_sales`)

* **Materialization & Composite Unique Key:** Configured `fact_sales` with `materialized='incremental'` and `unique_key=['order_id', 'product_id']` because an order (`order_id`) can contain multiple products (`product_id`).
* **Incremental Filtering:** Uses `{% if is_incremental() %}` to filter incoming records where `order_date >= (select max(order_date) from {{ this }})`.
* **Batch Deduplication Before `MERGE`:** Incoming incremental records are deduplicated on `(order_id, product_id)` (`sum(quantity)`, `max(order_date)`) before joining `dim_product`, preventing duplicate key matches during Snowflake `MERGE`.

---

## Challenges & Solutions

* **Duplicate & Null Keys in Raw Data:** Source tables contained duplicate entries and null/missing identifiers that could affect dimension grain and joins.
  * **Solution:** Handled filtering and deduplication in staging (`stg_*`) and dimension models before downstream mart joins.
* **Snowflake `MERGE` Duplicate Key Error:** Incremental runs on `fact_sales` initially failed when multiple source rows in a batch matched the same `['order_id', 'product_id']` key during `MERGE`.
  * **Solution:** Deduplicated the filtered incremental batch on `(order_id, product_id)` inside `fact_sales.sql`, ran `--full-refresh`, and verified clean incremental runs.
* **Stage Path & Object Context Issues:** Running `COPY INTO` against an unmatched path returned `0 files processed`, and querying a database name as a table triggered a compilation error.
  * **Solution:** Verified stage paths, queried explicit `RETAIL_DB.RAW_ZONE` tables for `COUNT(*)` checks, and captured clean validation screenshots.

---

## Verification Screenshots

Screenshots stored under `screenshots/` cover:
1. Cloud raw storage structure
2. Snowflake `RETAIL_DB.RAW_ZONE` table row counts
3. `dbt run` execution for staging and mart models
4. `dbt test` suite (`9/9` passed)
5. Five business reporting queries and results
6. `fact_sales` `--full-refresh` execution
7. Simulated update/insert in Snowflake
8. Incremental `dbt run --select fact_sales` execution
9. Post-run record verification and zero-duplicate check on `(order_id, product_id)`