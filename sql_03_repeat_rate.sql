-- 03_repeat_rate.sql  (SQL Server / T-SQL)
-- Purpose: how many customers place a second order?
-- Definition: delivered orders only; customers identified by customer_unique_id.
-- Run each query separately (highlight it, then execute).

-- 1. Headline: % of customers who never reordered
WITH cust AS (
  SELECT c.customer_unique_id, COUNT(*) AS n_orders
  FROM orders o
  JOIN customers c ON o.customer_id = c.customer_id
  WHERE o.order_status = 'delivered'
  GROUP BY c.customer_unique_id
)
SELECT COUNT(*) AS total_customers,
       SUM(CASE WHEN n_orders = 1 THEN 1 ELSE 0 END) AS never_reordered,
       ROUND(100.0 * SUM(CASE WHEN n_orders = 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS never_reordered_pct,
       SUM(CASE WHEN n_orders >= 2 THEN 1 ELSE 0 END) AS ordered_second_time,
       ROUND(100.0 * SUM(CASE WHEN n_orders >= 2 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct
FROM cust;

-- 2. Distribution: 1 order, 2 orders, 3+ orders
WITH cust AS (
  SELECT c.customer_unique_id, COUNT(*) AS n_orders
  FROM orders o
  JOIN customers c ON o.customer_id = c.customer_id
  WHERE o.order_status = 'delivered'
  GROUP BY c.customer_unique_id
)
SELECT orders_placed, COUNT(*) AS customers
FROM (
  SELECT CASE WHEN n_orders >= 3 THEN '3+'
              ELSE CAST(n_orders AS VARCHAR(10)) END AS orders_placed
  FROM cust
) AS x
GROUP BY orders_placed
ORDER BY orders_placed;

-- 3. Time from first to second order (supports choice of A/B test window)
WITH ranked AS (
  SELECT c.customer_unique_id,
         o.order_purchase_timestamp AS ts,
         ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                            ORDER BY o.order_purchase_timestamp) AS rn
  FROM orders o
  JOIN customers c ON o.customer_id = c.customer_id
  WHERE o.order_status = 'delivered'
),
gaps AS (
  SELECT a.customer_unique_id,
         DATEDIFF(SECOND, a.ts, b.ts) / 86400.0 AS days_to_second
  FROM ranked a
  JOIN ranked b ON a.customer_unique_id = b.customer_unique_id
               AND a.rn = 1 AND b.rn = 2
)
SELECT COUNT(*)                      AS repeaters,
       ROUND(AVG(days_to_second), 1) AS avg_days,
       ROUND(MIN(days_to_second), 1) AS min_days,
       ROUND(MAX(days_to_second), 1) AS max_days
FROM gaps;