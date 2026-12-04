-- Each contract returns an issue count. Empty source tables are separately
-- detected by the frozen-snapshot assertions; no invalid row is silently fixed.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_quality_checks AS
WITH line_totals AS (
    SELECT
        order_id,
        SUM(gross_paise) AS gross_paise,
        SUM(discount_paise) AS discount_paise,
        SUM(cogs_paise) AS cogs_paise
    FROM fact_order_items
    GROUP BY order_id
), first_dates AS (
    SELECT customer_id, MIN(order_date) AS first_order_date
    FROM vw_order_economics
    WHERE status = 'Delivered' AND delivered_date IS NOT NULL
    GROUP BY customer_id
)
SELECT 'duplicate_order_id' AS check_name, COUNT(*) - COUNT(DISTINCT order_id) AS issue_count
FROM fact_orders
UNION ALL
SELECT 'duplicate_line_id', COUNT(*) - COUNT(DISTINCT line_id) FROM fact_order_items
UNION ALL
SELECT 'duplicate_customer_id', COUNT(*) - COUNT(DISTINCT customer_id) FROM dim_customer
UNION ALL
SELECT 'duplicate_product_id', COUNT(*) - COUNT(DISTINCT product_id) FROM dim_product
UNION ALL
SELECT 'duplicate_marketing_grain', COUNT(*) - COUNT(DISTINCT `date`, channel_id) FROM fact_marketing
UNION ALL
SELECT 'orphan_order_customer', COUNT(*)
FROM fact_orders AS o LEFT JOIN dim_customer AS d ON d.customer_id = o.customer_id
WHERE d.customer_id IS NULL
UNION ALL
SELECT 'orphan_order_category', COUNT(*)
FROM fact_orders AS o LEFT JOIN dim_category AS d ON d.category_id = o.category_id
WHERE d.category_id IS NULL
UNION ALL
SELECT 'orphan_order_channel', COUNT(*)
FROM fact_orders AS o LEFT JOIN dim_channel AS d ON d.channel_id = o.channel_id
WHERE d.channel_id IS NULL
UNION ALL
SELECT 'orphan_order_date', COUNT(*)
FROM fact_orders AS o LEFT JOIN dim_date AS d ON d.`date` = o.order_date
WHERE d.`date` IS NULL
UNION ALL
SELECT 'orphan_item_order', COUNT(*)
FROM fact_order_items AS i LEFT JOIN fact_orders AS o ON o.order_id = i.order_id
WHERE o.order_id IS NULL
UNION ALL
SELECT 'orphan_item_product', COUNT(*)
FROM fact_order_items AS i LEFT JOIN dim_product AS p ON p.product_id = i.product_id
WHERE p.product_id IS NULL
UNION ALL
SELECT 'orphan_product_category', COUNT(*)
FROM dim_product AS p LEFT JOIN dim_category AS c ON c.category_id = p.category_id
WHERE c.category_id IS NULL
UNION ALL
SELECT 'orphan_customer_acquisition_channel', COUNT(*)
FROM dim_customer AS c LEFT JOIN dim_channel AS h ON h.channel_id = c.acquisition_channel_id
WHERE h.channel_id IS NULL
UNION ALL
SELECT 'orphan_marketing_channel', COUNT(*)
FROM fact_marketing AS m LEFT JOIN dim_channel AS h ON h.channel_id = m.channel_id
WHERE h.channel_id IS NULL
UNION ALL
SELECT 'orphan_marketing_date', COUNT(*)
FROM fact_marketing AS m LEFT JOIN dim_date AS d ON d.`date` = m.`date`
WHERE d.`date` IS NULL
UNION ALL
SELECT 'item_order_category_mismatch', COUNT(*)
FROM fact_order_items AS i
JOIN fact_orders AS o ON o.order_id = i.order_id
JOIN dim_product AS p ON p.product_id = i.product_id
WHERE p.category_id <> o.category_id
UNION ALL
SELECT 'item_order_money_mismatch', COUNT(*)
FROM vw_order_economics AS o LEFT JOIN line_totals AS t ON t.order_id = o.order_id
WHERE t.order_id IS NULL
   OR o.gross_paise <> t.gross_paise
   OR o.discount_paise <> t.discount_paise
   OR o.cogs_paise <> t.cogs_paise
UNION ALL
SELECT 'invalid_item_quantity_or_money', COUNT(*)
FROM fact_order_items
WHERE quantity < 1 OR gross_paise < 0 OR discount_paise < 0
   OR discount_paise > gross_paise OR cogs_paise < 0
UNION ALL
SELECT 'invalid_order_nonnegative_fields', COUNT(*)
FROM vw_order_economics
WHERE gross_paise < 0 OR discount_paise < 0 OR discount_paise > gross_paise
   OR refund_paise < 0 OR cogs_paise < 0 OR recovered_inventory_paise < 0
   OR fulfilment_paise < 0 OR payment_fee_paise < 0 OR reverse_logistics_paise < 0
UNION ALL
SELECT 'invalid_net_sales_identity', COUNT(*)
FROM vw_order_economics
WHERE net_sales_paise <> gross_paise - discount_paise - refund_paise
UNION ALL
SELECT 'invalid_net_product_cost_identity', COUNT(*)
FROM vw_order_economics
WHERE net_product_cost_paise <> cogs_paise - recovered_inventory_paise
UNION ALL
SELECT 'invalid_contribution_identity', COUNT(*)
FROM vw_order_economics
WHERE contribution_before_marketing_paise <>
      net_sales_paise - net_product_cost_paise - fulfilment_paise - payment_fee_paise - reverse_logistics_paise
UNION ALL
SELECT 'invalid_order_status', COUNT(*)
FROM fact_orders
WHERE status NOT IN ('Delivered', 'Cancelled', 'In transit')
UNION ALL
SELECT 'invalid_binary_flags', COUNT(*)
FROM fact_orders
WHERE return_flag NOT IN (0, 1) OR late_flag NOT IN (0, 1)
   OR delivery_eligible NOT IN (0, 1) OR return_mature NOT IN (0, 1) OR new_customer NOT IN (0, 1)
UNION ALL
SELECT 'invalid_order_dates', COUNT(*)
FROM fact_orders AS o CROSS JOIN analytics_snapshot AS s
WHERE o.order_date > s.snapshot_date OR o.promised_date < o.order_date
   OR o.delivered_date < o.order_date OR o.delivered_date > s.snapshot_date
UNION ALL
SELECT 'delivery_eligibility_mismatch', COUNT(*)
FROM fact_orders
WHERE delivery_eligible <> CASE WHEN status = 'Delivered' AND delivered_date IS NOT NULL THEN 1 ELSE 0 END
UNION ALL
SELECT 'late_flag_mismatch', COUNT(*)
FROM fact_orders
WHERE late_flag <> CASE WHEN delivery_eligible = 1 AND delivered_date > promised_date THEN 1 ELSE 0 END
UNION ALL
SELECT 'return_maturity_mismatch', COUNT(*)
FROM fact_orders AS o CROSS JOIN analytics_snapshot AS s
WHERE o.return_mature <> CASE
    WHEN o.delivery_eligible = 1 AND o.delivered_date <= DATE_SUB(s.snapshot_date, INTERVAL 30 DAY)
    THEN 1 ELSE 0 END
UNION ALL
SELECT 'customer_first_purchase_mismatch', COUNT(*)
FROM dim_customer AS c LEFT JOIN first_dates AS f ON f.customer_id = c.customer_id
WHERE NOT (c.first_order_date <=> f.first_order_date)
UNION ALL
SELECT 'negative_marketing_spend', COUNT(*) FROM fact_marketing WHERE spend_paise < 0
UNION ALL
SELECT 'missing_marketing_date_channel', COUNT(*)
FROM dim_date AS d CROSS JOIN dim_channel AS h
LEFT JOIN fact_marketing AS m ON m.`date` = d.`date` AND m.channel_id = h.channel_id
WHERE m.`date` IS NULL
UNION ALL
SELECT 'non_contiguous_calendar',
       DATEDIFF(MAX(`date`), MIN(`date`)) + 1 - COUNT(DISTINCT `date`)
FROM dim_date;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_reconciliation AS
SELECT
    'order_rows' AS check_name,
    CAST((SELECT COUNT(*) FROM fact_orders) AS DECIMAL(24, 4)) AS source_value,
    CAST((SELECT COUNT(*) FROM analytics_order_mart) AS DECIMAL(24, 4)) AS analytic_value
UNION ALL
SELECT 'order_net_sales', SUM(net_sales_paise),
       (SELECT SUM(net_sales_paise) FROM analytics_order_mart)
FROM vw_order_economics
UNION ALL
SELECT 'order_contribution', SUM(contribution_before_marketing_paise),
       (SELECT SUM(contribution_before_marketing_paise) FROM analytics_order_mart)
FROM vw_order_economics
UNION ALL
SELECT 'item_rows', COUNT(*), (SELECT COUNT(*) FROM analytics_item_mart)
FROM fact_order_items
UNION ALL
SELECT 'item_gross', SUM(gross_paise), (SELECT SUM(gross_paise) FROM analytics_item_mart)
FROM fact_order_items
UNION ALL
SELECT 'item_discount', SUM(discount_paise), (SELECT SUM(discount_paise) FROM analytics_item_mart)
FROM fact_order_items
UNION ALL
SELECT 'item_cogs', SUM(cogs_paise), (SELECT SUM(item_cogs_paise) FROM analytics_product_summary)
FROM fact_order_items
UNION ALL
SELECT 'recognized_units', SUM(i.quantity * o.delivery_eligible),
       (SELECT SUM(recognized_units) FROM analytics_item_mart)
FROM fact_order_items AS i JOIN fact_orders AS o ON o.order_id = i.order_id
UNION ALL
SELECT 'basket_order_rows', COUNT(*), (SELECT COUNT(*) FROM analytics_basket_orders)
FROM fact_orders
UNION ALL
SELECT 'basket_order_sales', SUM(net_sales_paise), (SELECT SUM(net_sales_paise) FROM analytics_basket_orders)
FROM vw_order_economics
UNION ALL
SELECT 'segment_orders', COUNT(*), (SELECT SUM(orders) FROM analytics_segment_totals)
FROM fact_orders
UNION ALL
SELECT 'segment_net_sales', SUM(net_sales_paise), (SELECT SUM(net_sales_paise) FROM analytics_segment_totals)
FROM vw_order_economics
UNION ALL
SELECT 'segment_exposure', SUM(GREATEST(-contribution_before_marketing_paise, 0)),
       (SELECT SUM(negative_exposure_paise) FROM analytics_segment_totals)
FROM vw_order_economics
UNION ALL
SELECT 'marketing_total', SUM(spend_paise), (SELECT SUM(marketing_paise) FROM analytics_day_channel)
FROM fact_marketing
UNION ALL
SELECT 'monthly_sales', SUM(net_sales_paise), (SELECT SUM(net_sales_paise) FROM analytics_monthly_commerce)
FROM vw_order_economics
UNION ALL
SELECT 'channel_orders', COUNT(*), (SELECT SUM(orders) FROM analytics_channel_summary)
FROM fact_orders
UNION ALL
SELECT 'channel_after_marketing',
       SUM(contribution_before_marketing_paise) - (SELECT SUM(spend_paise) FROM fact_marketing),
       (SELECT SUM(after_marketing_paise) FROM analytics_channel_summary)
FROM vw_order_economics
UNION ALL
SELECT 'financial_bridge',
       SUM(contribution_before_marketing_paise) - (SELECT SUM(spend_paise) FROM fact_marketing),
       (SELECT SUM(signed_paise) FROM analytics_financial_bridge)
FROM vw_order_economics
UNION ALL
SELECT 'payment_orders', COUNT(*), (SELECT SUM(orders) FROM analytics_payment_status)
FROM fact_orders
UNION ALL
SELECT 'discount_orders', COUNT(*), (SELECT SUM(orders) FROM analytics_discount_summary)
FROM fact_orders
UNION ALL
SELECT 'customer_profiles', COUNT(*), (SELECT COUNT(*) FROM analytics_customer_profile)
FROM dim_customer
UNION ALL
SELECT 'cohort_customer_partition', COUNT(*), (SELECT SUM(eligible_customers) FROM analytics_cohort_summary)
FROM analytics_cohort_customers
UNION ALL
SELECT 'cohort_repeat_partition', SUM(repeat_90d), (SELECT SUM(repeat_customers) FROM analytics_cohort_summary)
FROM analytics_cohort_customers;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_failed_contracts AS
SELECT check_name, CAST(issue_count AS DECIMAL(24, 4)) AS difference
FROM analytics_quality_checks
WHERE issue_count <> 0 OR issue_count IS NULL
UNION ALL
SELECT check_name, analytic_value - source_value
FROM analytics_reconciliation
WHERE NOT (source_value <=> analytic_value);
