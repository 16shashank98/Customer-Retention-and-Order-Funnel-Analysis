-- 01_explore.sql 
-- Purpose: understand the data before analysing it.
-- Tables: orders, customers, items, reviews, products, category_translation
-- ASSUMPTION: date columns were imported as DATETIME2 (blanks as NULL)
-- Run each query separately (highlight it, then execute).

-- 0. Check column data types of the orders table
SELECT COLUMN_NAME, DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'orders';

-- 1. Size of each main table
SELECT 'orders' AS tbl, COUNT(*) AS row_count FROM orders
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'items',     COUNT(*) FROM items
UNION ALL SELECT 'reviews',   COUNT(*) FROM reviews;

-- 2. Date range of the orders placed
SELECT MIN(order_purchase_timestamp) AS first_order,
       MAX(order_purchase_timestamp) AS last_order
FROM orders;

-- 3. Order status breakdown
SELECT order_status,
       COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM orders), 2) AS pct
FROM orders
GROUP BY order_status
ORDER BY orders DESC;

-- 4. Grain check: customer_id is generated per order,
--    customer_unique_id identifies the actual person
SELECT COUNT(DISTINCT customer_id)        AS distinct_customer_ids,
       COUNT(DISTINCT customer_unique_id) AS distinct_real_customers
FROM customers;

-- 5. Monthly order volume (Jan 2017 - Aug 2018 only, complete months)
SELECT CONVERT(CHAR(7), order_purchase_timestamp, 120) AS order_month,
       COUNT(*) AS orders
FROM orders
WHERE order_purchase_timestamp >= '2017-01-01'
  AND order_purchase_timestamp <  '2018-09-01'
GROUP BY CONVERT(CHAR(7), order_purchase_timestamp, 120)
ORDER BY order_month;

-- 6. Data quality: some orders have more than one review row
SELECT COUNT(*) AS orders_with_multiple_reviews
FROM (
  SELECT order_id
  FROM reviews
  GROUP BY order_id
  HAVING COUNT(*) > 1
) AS d;