# Proposed A/B Test: Post-Delivery Cross-Sell Offer

> **Status: proposed design, not run.** The Olist data is historical, so no live experiment was possible. This document shows how I would test the recommendation from the retention analysis.

## 1. Background

From the analysis of ~93K Olist customers:

- 97.0% of customers never place a second order.
- Repeat rate varies far more by **first-order product category** (0.9% to 8.4%) than by review score (3.05% vs 3.31%) or late delivery (2.18% vs 2.99%).
- Home and household categories (bed_bath_table, furniture_decor, home_confort, home_appliances) cover **9,632 first-time customers with a combined ever-repeat rate of 4.7%** (454 repeaters), above the ~3% average.

The data shows who already repeats more. It does **not** show who responds to an offer, which is what this test measures.

## 2. Hypothesis

- **H0:** A post-delivery cross-sell offer does not change the 60-day repeat-purchase rate of first-time home and household buyers.
- **H1:** The offer increases the 60-day repeat-purchase rate.

## 3. Design

| Item | Decision |
|---|---|
| Population | New customers (first-ever order) whose order was **delivered**, where the first item is in bed_bath_table, furniture_decor, home_confort or home_appliances |
| Unit of randomisation | `customer_unique_id` (not order, to avoid one person landing in both groups) |
| Assignment | Random 50/50, made once when delivery is confirmed |
| Control | No message (true holdout) |
| Treatment | One message 7 days after delivery with an offer on related home items, valid for 30 days |
| Exposure window | 60 days from delivery date |
| Exclusions | Customers with a complaint or open return on the first order; employees/test accounts |

## 4. Metrics

| Type | Metric | Definition |
|---|---|---|
| **Primary** | 60-day repeat rate | Share of customers with a second delivered order within 60 days of first delivery |
| Secondary | Revenue per customer (60 days) | Total delivered order value per assigned customer |
| Secondary | Days to second order | Among repeaters |
| **Guardrail** | Contribution margin per customer | Margin after discount cost, compared with control |
| **Guardrail** | Complaint / unsubscribe rate | Must not rise materially in treatment |
| **Guardrail** | Review score of the second order | Should not fall |

**Why 60 days:** to be confirmed from the data. Run the time-to-second-order query (below) first. If most repeat orders happen after 60 days, lengthen the window.

## 5. Sample size

Two-sided test, 5% significance, 80% power, equal groups. The required sample depends on the baseline repeat rate and the smallest lift worth detecting.

| Baseline 60-day repeat | Detectable lift | Per group | Total |
|---|---|---|---|
| 2.0% | +1.0 pt | 3,826 | 7,652 |
| 2.0% | +2.0 pt | 1,141 | 2,282 |
| 3.0% | +1.0 pt | 5,301 | 10,602 |
| 3.0% | +2.0 pt | 1,506 | 3,012 |
| 4.7% | +1.0 pt | 7,738 | 15,476 |
| 4.7% | +2.0 pt | 2,109 | 4,218 |

(Computed with the standard two-proportion sample-size formula; verify with any online calculator.)

**Baseline caveat:** the 4.7% figure is the *ever-repeat* rate over up to about two years. The true **60-day** baseline will be lower, so use the 2-3% rows until you measure it with the query in section 9.

**Duration at Olist-like volume:** about 480 eligible new customers arrive per month (9,632 over roughly 20 months). At that volume:

- 3% baseline, +2 pt lift: ~3,000 customers, **about 6 months**.
- 3% baseline, +1 pt lift: ~10,600 customers, **about 22 months** (impractical).

So at this traffic only a lift of about 2 points or more is realistically detectable. A larger marketplace would reach the same sample in days or weeks.

## 6. Minimum lift that makes business sense (break-even)

The minimum detectable effect should be the **break-even lift**, not an arbitrary number.

Let `m` = margin rate before discount, `d` = discount rate, `p_C` = control repeat rate, `p_T` = treatment repeat rate. Assuming (conservatively) every treated repeater uses the offer, the offer pays for itself when:

```
p_T × (m − d)  >  p_C × m
```

**Illustrative example (assumed margin, not from the data):** `m` = 25%, `d` = 10%, `p_C` = 4.7%
→ `p_T` must exceed 4.7% × 0.25 / 0.15 ≈ **7.8%**, a lift of about **3.1 points**.

Takeaway: a 10% coupon on a 25% margin needs a large lift to break even. Test cheaper variants too (smaller discount, free shipping, no discount but a recommendation email). The Olist data has no cost or margin field, so replace `m` with real figures before drawing conclusions.

## 7. Analysis plan (fixed before the test starts)

1. **Sample ratio check:** confirm the split is ~50/50. A mismatch means assignment is broken.
2. **Balance check:** compare control and treatment on category mix, state and first-order value.
3. **Primary test:** two-proportion z-test on 60-day repeat rate. Report the **difference with a 95% confidence interval**, not only the p-value.
4. **Guardrails:** compare margin per customer, complaint rate and second-order review score.
5. **No peeking:** analyse once, at the pre-set sample size or end date. Stopping early when p < 0.05 inflates false positives.
6. **Segment cuts** (by category, state, order value) are exploratory and labelled as such.

## 8. Decision rule

| Outcome | Action |
|---|---|
| Significant lift **and** margin per customer is higher than control | **Ship** to all eligible customers |
| Significant lift but margin per customer is lower | **Iterate:** try a smaller discount or free shipping |
| No significant lift | **Stop**, report the result honestly, and revisit the hypothesis |
| Complaint rate or second-order review score worsens | **Stop**, regardless of lift |

## 9. Queries to run before launching (SQL Server)

**Baseline 60-day repeat rate** for the eligible population:

```sql
WITH ranked AS (
  SELECT c.customer_unique_id, o.order_id,
         o.order_delivered_customer_date AS delivered,
         o.order_purchase_timestamp      AS ts,
         ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                            ORDER BY o.order_purchase_timestamp) AS rn
  FROM orders o
  JOIN customers c ON o.customer_id = c.customer_id
  WHERE o.order_status = 'delivered'
    AND o.order_delivered_customer_date IS NOT NULL
),
first_o AS (SELECT * FROM ranked WHERE rn = 1),
second_o AS (SELECT * FROM ranked WHERE rn = 2)
SELECT COUNT(*) AS customers,
       SUM(CASE WHEN s.ts IS NOT NULL
                 AND s.ts <= DATEADD(DAY, 60, f.delivered) THEN 1 ELSE 0 END) AS repeat_60d,
       ROUND(100.0 * SUM(CASE WHEN s.ts IS NOT NULL
                 AND s.ts <= DATEADD(DAY, 60, f.delivered) THEN 1 ELSE 0 END)
             / COUNT(*), 2) AS repeat_60d_pct
FROM first_o f
LEFT JOIN second_o s ON s.customer_unique_id = f.customer_unique_id;
```

Add a join to `items`, `products` and `category_translation` (as in `06_category.sql`) with a filter on the four home and household categories to get the baseline for the eligible population.

**Average order value** (for the break-even calculation):

```sql
SELECT ROUND(AVG(order_value), 2) AS avg_order_value
FROM (SELECT order_id, SUM(price) AS order_value FROM items GROUP BY order_id) AS v;
```

## 10. Risks and limitations

- **Cannibalisation:** some customers would have returned anyway. The holdout group handles this, since control contains them too.
- **Discount-hunting:** offer takers may be low-margin buyers, which is why margin is a guardrail.
- **Spillover:** customers in one household could receive different treatments. This is minor at this scale.
- **Novelty effect:** a short test may overstate a lasting effect.
- **Low volume:** at roughly 480 eligible customers a month, only lifts of about 2 points or more are detectable in a reasonable time.
- **Observational baseline:** the baseline comes from historical data, not an experiment, and does not show causal response to offers.
