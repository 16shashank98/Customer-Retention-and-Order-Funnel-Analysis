-- 07_late_delivery.sql  (SQL Server)
-- Purpose: do customers whose FIRST order arrived late repeat less often?
-- "Late" = delivered after Olist's estimated delivery date.
-- Run each query separately (highlight it, then execute).

-- 1. Late vs on-time
WITH ranked AS (
  SELECT c.customer_unique_id,
         o.order_id,
         o.order_delivered_customer_date AS delivered,
         o.order_estimated_delivery_date AS estimated,
         ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                            ORDER BY o.order_purchase_timestamp) AS rn
  FROM orders o
  JOIN customers c ON o.customer_id = c.customer_id
  WHERE o.order_status = 'delivered'
    AND o.order_delivered_customer_date IS NOT NULL
    AND o.order_estimated_delivery_date IS NOT NULL
    -- Robustness check (optional): AND o.order_purchase_timestamp < '2018-03-01'
),
totals AS (
  SELECT customer_unique_id, COUNT(*) AS n_orders
  FROM ranked
  GROUP BY customer_unique_id
),
labelled AS (
  SELECT f.customer_unique_id,
         CASE WHEN f.delivered > f.estimated THEN 'late' ELSE 'on_time' END AS delivery
  FROM ranked f
  WHERE f.rn = 1
)
SELECT l.delivery,
       COUNT(*) AS customers,
       SUM(CASE WHEN t.n_orders > 1 THEN 1 ELSE 0 END) AS repeaters,
       ROUND(100.0 * SUM(CASE WHEN t.n_orders > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct
FROM labelled l
JOIN totals t ON t.customer_unique_id = l.customer_unique_id
GROUP BY l.delivery;

-- 2. How late? Severity buckets
WITH ranked AS (
  SELECT c.customer_unique_id,
         o.order_id,
         DATEDIFF(SECOND, o.order_estimated_delivery_date,
                          o.order_delivered_customer_date) / 86400.0 AS days_late,
         ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                            ORDER BY o.order_purchase_timestamp) AS rn
  FROM orders o
  JOIN customers c ON o.customer_id = c.customer_id
  WHERE o.order_status = 'delivered'
    AND o.order_delivered_customer_date IS NOT NULL
    AND o.order_estimated_delivery_date IS NOT NULL
),
totals AS (
  SELECT customer_unique_id, COUNT(*) AS n_orders
  FROM ranked
  GROUP BY customer_unique_id
),
bucketed AS (
  SELECT f.customer_unique_id,
         CASE
           WHEN f.days_late <= 0 THEN '1_on_time_or_early'
           WHEN f.days_late <= 3 THEN '2_late_1-3_days'
           WHEN f.days_late <= 7 THEN '3_late_4-7_days'
           ELSE                       '4_late_8+_days'
         END AS bucket
  FROM ranked f
  WHERE f.rn = 1
)
SELECT b.bucket,
       COUNT(*) AS customers,
       SUM(CASE WHEN t.n_orders > 1 THEN 1 ELSE 0 END) AS repeaters,
       ROUND(100.0 * SUM(CASE WHEN t.n_orders > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct
FROM bucketed b
JOIN totals t ON t.customer_unique_id = b.customer_unique_id
GROUP BY b.bucket
ORDER BY b.bucket;

-- Check repeater counts in each bucket before drawing conclusions;
-- buckets with under ~30 repeaters are unreliable.