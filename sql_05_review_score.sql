-- 05_review_score.sql  (SQL Server / T-SQL)
-- Purpose: does the review score on a customer's FIRST order predict repeat purchase?
-- Hypothesis: a bad first experience lowers repeat purchase.
--
-- Data quality: some orders have multiple review rows, which would double-count customers
-- one_review keeps a single row per order (MAX score is used while addressing multiple reviews, if present)

WITH one_review AS (
  SELECT order_id, MAX(review_score) AS review_score
  FROM reviews
  GROUP BY order_id
),
ranked AS (
  SELECT c.customer_unique_id,
         o.order_id,
         ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                            ORDER BY o.order_purchase_timestamp) AS rn
  FROM orders o
  JOIN customers c ON o.customer_id = c.customer_id
  WHERE o.order_status = 'delivered'
),
totals AS (
  SELECT customer_unique_id, COUNT(*) AS n_orders
  FROM ranked
  GROUP BY customer_unique_id
)
SELECT r.review_score,
       COUNT(*) AS customers,
       SUM(CASE WHEN t.n_orders > 1 THEN 1 ELSE 0 END) AS repeaters,
       ROUND(100.0 * SUM(CASE WHEN t.n_orders > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct
FROM ranked f
JOIN totals t     ON t.customer_unique_id = f.customer_unique_id
JOIN one_review r ON r.order_id = f.order_id
WHERE f.rn = 1
GROUP BY r.review_score
ORDER BY r.review_score;

-- Customers whose first order has no review are excluded by the join.