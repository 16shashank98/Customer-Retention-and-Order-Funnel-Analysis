-- 04_cohorts.sql  (SQL Server / T-SQL)
-- Purpose: of the customers who first bought in each month (the cohort),
--          how many ever came back in a later month?
-- Uses delivered orders only, consistent with the other files.

WITH orders_c AS (
  SELECT c.customer_unique_id,
         CONVERT(CHAR(7), o.order_purchase_timestamp, 120) AS order_month
  FROM orders o
  JOIN customers c ON o.customer_id = c.customer_id
  WHERE o.order_status = 'delivered'
),
first_m AS (
  SELECT customer_unique_id, MIN(order_month) AS cohort_month
  FROM orders_c
  GROUP BY customer_unique_id
)
SELECT f.cohort_month,
       COUNT(DISTINCT f.customer_unique_id) AS cohort_size,
       COUNT(DISTINCT CASE WHEN oc.order_month > f.cohort_month
                           THEN f.customer_unique_id END) AS returned_later,
       ROUND(100.0 * COUNT(DISTINCT CASE WHEN oc.order_month > f.cohort_month
                                         THEN f.customer_unique_id END)
             / COUNT(DISTINCT f.customer_unique_id), 2) AS returned_pct
FROM first_m f
JOIN orders_c oc ON oc.customer_unique_id = f.customer_unique_id
GROUP BY f.cohort_month
ORDER BY f.cohort_month;

-- Caveat: later cohorts (2018) had less time to return, so their
-- rates are naturally lower. Compare cohorts with similar time windows.