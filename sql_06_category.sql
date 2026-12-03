-- 06_category.sql  (SQL Server)
-- Purpose: repeat rate by the product category of a customer's FIRST order.
-- Extra tables: products, category_translation (English category names).
--
-- Design choices:
--  * order_item_id = 1 -> one item per order, so a customer is counted once
--  * LEFT JOIN on translation keeps categories without an English name
--  * HAVING COUNT(*) >= 200 drops tiny categories where a few repeaters swing the rate

WITH ranked AS (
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
),
first_orders AS (
  SELECT f.customer_unique_id,
         COALESCE(t.product_category_name_english,
                  p.product_category_name,
                  'unknown') AS category
  FROM ranked f
  JOIN items i    ON i.order_id = f.order_id AND i.order_item_id = 1
  JOIN products p ON p.product_id = i.product_id
  LEFT JOIN category_translation AS t ON t.product_category_name = p.product_category_name
  WHERE f.rn = 1
)
SELECT fo.category,
       COUNT(*) AS customers,
       SUM(CASE WHEN tot.n_orders > 1 THEN 1 ELSE 0 END) AS repeaters,
       ROUND(100.0 * SUM(CASE WHEN tot.n_orders > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS repeat_rate_pct
FROM first_orders fo
JOIN totals tot ON tot.customer_unique_id = fo.customer_unique_id
GROUP BY fo.category
HAVING COUNT(*) >= 200
ORDER BY repeat_rate_pct DESC;