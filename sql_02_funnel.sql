-- 02_funnel.sql  (SQL Server / T-SQL)
-- Purpose: order FULFILMENT funnel (starts at order placement,
--          not a browse-to-purchase conversion funnel).
-- COUNT(column) ignores NULLs, so each count = orders that reached that stage.

-- 1. Orders reaching each stage
SELECT
  COUNT(*)                              AS placed,
  COUNT(order_approved_at)              AS approved,
  COUNT(order_delivered_carrier_date)   AS shipped,
  COUNT(order_delivered_customer_date)  AS delivered
FROM orders ;

-- 2. Loss at each stage as % of all placed orders
WITH f AS (
  SELECT
    COUNT(*)                             AS placed,
    COUNT(order_approved_at)             AS approved,
    COUNT(order_delivered_carrier_date)  AS shipped,
    COUNT(order_delivered_customer_date) AS delivered 
  FROM orders
)

SELECT 'placed -> approved' AS step, placed - approved AS orders_lost,
       ROUND(100.0 * (placed - approved) / placed, 2) AS pct_of_all_orders FROM f
UNION ALL
SELECT 'approved -> shipped', approved - shipped,
       ROUND(100.0 * (approved - shipped) / placed, 2) FROM f
UNION ALL
SELECT 'shipped -> delivered', shipped - delivered,
       ROUND(100.0 * (shipped - delivered) / placed, 2) FROM f;

-- 3. What happened to approved-but-not-shipped orders?
SELECT order_status, COUNT(*) AS orders
FROM orders
WHERE order_approved_at IS NOT NULL
  AND order_delivered_carrier_date IS NULL
GROUP BY order_status
ORDER BY orders DESC;

-- 4. Shipped-but-not-delivered, grouped by purchase month
--    (mostly last few months, they were likely still in transit)
SELECT CONVERT(CHAR(7), order_purchase_timestamp, 120) AS order_month,
       order_status,
       COUNT(*) AS orders
FROM orders
WHERE order_delivered_carrier_date IS NOT NULL
  AND order_delivered_customer_date IS NULL
GROUP BY CONVERT(CHAR(7), order_purchase_timestamp, 120), order_status
ORDER BY order_month;

-- 5. Revenue attached to orders that never reached the customer
--    (approximate: not every order has item rows)
SELECT o.order_status,
       COUNT(DISTINCT o.order_id) AS orders,
       ROUND(SUM(i.price), 0)     AS revenue_not_delivered
FROM orders o
JOIN items i ON i.order_id = o.order_id
WHERE o.order_delivered_customer_date IS NULL
GROUP BY o.order_status
ORDER BY revenue_not_delivered DESC;