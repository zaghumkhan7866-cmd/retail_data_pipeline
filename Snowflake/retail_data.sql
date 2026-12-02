-- Database & schema creation.
CREATE DATABASE IF NOT EXISTS RETAIL_DB;
USE DATABASE RETAIL_DB;

CREATE SCHEMA IF NOT EXISTS RAW_ZONE;
USE SCHEMA RAW_ZONE;

-- Customers Table
CREATE OR REPLACE TABLE raw_customers (
    customer_id VARCHAR,
    country VARCHAR,
    customer_name VARCHAR
);

-- Products Table
CREATE OR REPLACE TABLE raw_products (
    product_id VARCHAR,
    product_name VARCHAR,
    unit_price FLOAT,
    category VARCHAR
);

-- Sales Fact Table
CREATE OR REPLACE TABLE raw_sales (
    order_id VARCHAR,
    customer_id VARCHAR,
    product_id VARCHAR,
    quantity NUMBER,
    order_date TIMESTAMP_NTZ
);
-- CSV File Format (To skip Headers)
CREATE OR REPLACE FILE FORMAT csv_file_format
  TYPE = 'CSV'
  FIELD_DELIMITER = ','
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  EMPTY_FIELD_AS_NULL = TRUE;

-- S3 Stage Creation.
CREATE OR REPLACE STAGE s3_retail_stage
  URL = 's3://retail-data-pipeline-bucket-project/raw/'
  CREDENTIALS = (AWS_KEY_ID = 'secretkey' AWS_SECRET_KEY = 'secret/key')
  FILE_FORMAT = csv_file_format;

  -- Load Customers Data
COPY INTO raw_customers
FROM @s3_retail_stage/customers/2026/01/10/
FILE_FORMAT = (FORMAT_NAME = csv_file_format)
ON_ERROR = 'CONTINUE';

-- Load Products Data
COPY INTO raw_products
FROM @s3_retail_stage/products/2026/01/10/
FILE_FORMAT = (FORMAT_NAME = csv_file_format)
ON_ERROR = 'CONTINUE';

-- Load Sales Data
COPY INTO raw_sales
FROM @s3_retail_stage/sales/2026/01/10/
FILE_FORMAT = (FORMAT_NAME = csv_file_format)
ON_ERROR = 'CONTINUE';

SELECT COUNT(*) FROM RETAIL_DB;

SELECT 'CUSTOMERS' AS table_name, COUNT(*) AS row_count FROM RETAIL_DB.RAW_ZONE.raw_customers
UNION ALL
SELECT 'PRODUCTS', COUNT(*) FROM RETAIL_DB.RAW_ZONE.raw_products
UNION ALL
SELECT 'SALES', COUNT(*) FROM RETAIL_DB.RAW_ZONE.raw_sales;


USE DATABASE RETAIL_DB;
USE SCHEMA RAW_ZONE;

SELECT * FROM dim_customer;
SELECT * FROM dim_product;
SELECT * FROM fact_sales;

--1. Total Sales Revenue
SELECT
    ROUND(SUM(total_revenue), 2) AS total_sales_revenue
FROM RETAIL_DB.RAW_ZONE.fact_sales;

--2. Top Five Selling Products
SELECT
    p.product_id,
    p.product_name,
    p.category,
    SUM(f.quantity) AS total_units_sold,
    ROUND(SUM(f.total_revenue), 2) AS total_product_revenue
FROM RETAIL_DB.RAW_ZONE.fact_sales f
JOIN RETAIL_DB.RAW_ZONE.dim_product p
    ON f.product_id = p.product_id
GROUP BY 1, 2, 3
ORDER BY total_units_sold DESC
LIMIT 5;

--3. Country with Highest Revenue

SELECT
    c.country,
    ROUND(SUM(f.total_revenue), 2) AS total_country_revenue
FROM RETAIL_DB.RAW_ZONE.fact_sales f
JOIN RETAIL_DB.RAW_ZONE.dim_customer c
    ON f.customer_id = c.customer_id
GROUP BY 1
ORDER BY total_country_revenue DESC
LIMIT 1;

--4. Monthly Sales Totals (From dbt Mart Model)
SELECT
    sales_month,
    total_quantity_sold,
    ROUND(total_monthly_revenue, 2) AS total_monthly_revenue
FROM RETAIL_DB.RAW_ZONE.agg_monthly_sales
ORDER BY sales_month;

--5. Number of Unique Purchasing Customers
SELECT
    COUNT(DISTINCT customer_id) AS unique_purchasing_customers
FROM RETAIL_DB.RAW_ZONE.fact_sales;

-- 1. Pehle row count dekhein
SELECT COUNT(*) AS before_count FROM RETAIL_DB.RAW_ZONE.fact_sales;

-- 2. Ek existing row ko update karein (order_date aaj ki kar dein taake incremental filter pick kare)
UPDATE RETAIL_DB.RAW_ZONE.raw_sales
SET quantity = quantity + 1,
    order_date = CURRENT_TIMESTAMP()
WHERE order_id = (SELECT order_id FROM RETAIL_DB.RAW_ZONE.raw_sales LIMIT 1)
  AND product_id = (SELECT product_id FROM RETAIL_DB.RAW_ZONE.raw_sales LIMIT 1);

-- 3. New record insertion
INSERT INTO RETAIL_DB.RAW_ZONE.raw_sales (order_id, customer_id, product_id, quantity, order_date)
SELECT
    '999999',
    customer_id,
    product_id,
    2,
    CURRENT_TIMESTAMP()
FROM RETAIL_DB.RAW_ZONE.raw_sales
LIMIT 1;

-- New record check
SELECT * FROM RETAIL_DB.RAW_ZONE.raw_sales WHERE order_id = '999999';

-- Confirmation of duplicate (order_id, product_id)
SELECT order_id, product_id, COUNT(*) AS cnt
FROM RETAIL_DB.RAW_ZONE.fact_sales
GROUP BY order_id, product_id
HAVING COUNT(*) > 1;

--Elimination of new record
DELETE FROM RETAIL_DB.RAW_ZONE.raw_sales
WHERE order_id = '999999'
  AND ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_date) > 1;

  DELETE FROM RETAIL_DB.RAW_ZONE.raw_sales
WHERE order_id = '999999'
  AND (order_id, product_id, quantity, order_date) IN (
      SELECT order_id, product_id, quantity, order_date
      FROM RETAIL_DB.RAW_ZONE.raw_sales
      WHERE order_id = '999999'
      LIMIT 1
  );