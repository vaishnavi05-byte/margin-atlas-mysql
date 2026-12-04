CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_payment_status AS
SELECT
    payment_method,
    status,
    COUNT(*) AS orders,
    SUM(delivered_order) AS delivered_orders,
    SUM(shipped_order) AS shipped_orders,
    SUM(cancelled_order) AS cancelled_orders,
    SUM(net_sales_paise) AS net_sales_paise,
    SUM(contribution_before_marketing_paise) AS contribution_paise,
    SUM(fulfilment_paise) AS fulfilment_paise,
    SUM(payment_fee_paise) AS payment_fee_paise,
    SUM(reverse_logistics_paise) AS reverse_logistics_paise,
    SUM(service_cost_paise) AS service_cost_paise,
    SUM(fulfilment_paise) / NULLIF(SUM(shipped_order), 0) AS fulfilment_per_shipped_order_paise,
    SUM(payment_fee_paise) / NULLIF(SUM(delivery_eligible), 0) AS fee_per_delivered_order_paise,
    SUM(return_mature) AS mature_orders,
    SUM(mature_return) AS mature_returns,
    SUM(mature_return) / NULLIF(SUM(return_mature), 0) AS mature_return_rate
FROM analytics_order_mart
GROUP BY payment_method, status;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_discount_summary AS
SELECT
    discount_band,
    discount_band_sort,
    COUNT(*) AS orders,
    SUM(delivered_order) AS delivered_orders,
    SUM(gross_paise) AS gross_paise,
    SUM(discount_paise) AS discount_paise,
    SUM(discount_paise) / NULLIF(SUM(gross_paise), 0) AS weighted_discount_rate,
    SUM(net_sales_paise) AS net_sales_paise,
    SUM(contribution_before_marketing_paise) AS contribution_paise,
    SUM(contribution_before_marketing_paise) / NULLIF(COUNT(*), 0) AS contribution_per_placed_order_paise,
    SUM(negative_order) AS negative_orders,
    SUM(negative_exposure_paise) AS negative_exposure_paise,
    SUM(return_mature) AS mature_orders,
    SUM(mature_return) AS mature_returns,
    SUM(mature_return) / NULLIF(SUM(return_mature), 0) AS mature_return_rate
FROM analytics_order_mart
GROUP BY discount_band, discount_band_sort;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_return_month_region AS
SELECT
    purchase_month,
    region,
    COUNT(*) AS placed_orders,
    SUM(delivery_eligible) AS delivery_eligible_orders,
    SUM(late_flag) AS late_orders,
    SUM(late_flag) / NULLIF(SUM(delivery_eligible), 0) AS late_rate,
    SUM(return_mature) AS mature_orders,
    SUM(mature_return) AS mature_returns,
    SUM(mature_late_order) AS mature_late_orders,
    SUM(mature_return) / NULLIF(SUM(return_mature), 0) AS mature_return_rate,
    SUM(mature_late_order) / NULLIF(SUM(return_mature), 0) AS mature_late_rate,
    SUM(CASE WHEN return_mature = 1 THEN discount_paise ELSE 0 END) AS mature_discount_paise,
    SUM(CASE WHEN return_mature = 1 THEN gross_paise ELSE 0 END) AS mature_gross_paise,
    SUM(CASE WHEN return_mature = 1 THEN contribution_before_marketing_paise ELSE 0 END) AS mature_contribution_paise,
    SUM(scenario_return_base_paise) AS scenario_return_base_paise
FROM analytics_order_mart
GROUP BY purchase_month, region;

-- The groups describe observed outcomes. They do not identify a causal effect
-- of delivery lateness, promotions or a proposed operational intervention.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_late_return_association AS
SELECT
    late_flag,
    COUNT(*) AS mature_orders,
    SUM(return_flag) AS mature_returns,
    SUM(return_flag) / NULLIF(COUNT(*), 0) AS mature_return_rate,
    SUM(contribution_before_marketing_paise) AS contribution_paise,
    SUM(contribution_before_marketing_paise) / NULLIF(COUNT(*), 0) AS contribution_per_mature_order_paise,
    SUM(refund_paise) AS refund_paise,
    SUM(reverse_logistics_paise) AS reverse_logistics_paise
FROM analytics_order_mart
WHERE return_mature = 1
GROUP BY late_flag;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_financial_bridge AS
SELECT
    1 AS step_order, 'Gross merchandise' AS component,
    SUM(gross_paise) AS signed_paise
FROM analytics_order_mart
UNION ALL
SELECT 2, 'Discounts', -SUM(discount_paise) FROM analytics_order_mart
UNION ALL
SELECT 3, 'Refunds', -SUM(refund_paise) FROM analytics_order_mart
UNION ALL
SELECT 4, 'Product cost', -SUM(cogs_paise) FROM analytics_order_mart
UNION ALL
SELECT 5, 'Recovered inventory', SUM(recovered_inventory_paise) FROM analytics_order_mart
UNION ALL
SELECT 6, 'Fulfilment', -SUM(fulfilment_paise) FROM analytics_order_mart
UNION ALL
SELECT 7, 'Payment fees', -SUM(payment_fee_paise) FROM analytics_order_mart
UNION ALL
SELECT 8, 'Reverse logistics', -SUM(reverse_logistics_paise) FROM analytics_order_mart
UNION ALL
SELECT 9, 'Marketing', -SUM(spend_paise) FROM fact_marketing;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_financial_bridge_running AS
SELECT
    step_order,
    component,
    signed_paise,
    SUM(signed_paise) OVER (ORDER BY step_order ROWS UNBOUNDED PRECEDING) AS running_contribution_paise
FROM analytics_financial_bridge;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_basket_summary AS
SELECT
    basket_band,
    COUNT(*) AS placed_orders,
    SUM(delivery_eligible) AS delivered_orders,
    SUM(source_units) AS source_units,
    SUM(recognized_units) AS recognized_units,
    SUM(net_sales_paise) AS net_sales_paise,
    SUM(contribution_before_marketing_paise) AS contribution_paise,
    SUM(merchandise_margin_paise) AS merchandise_margin_paise,
    SUM(return_mature) AS mature_orders,
    SUM(mature_return) AS mature_returns,
    SUM(mature_return) / NULLIF(SUM(return_mature), 0) AS mature_return_rate,
    SUM(net_sales_paise) / NULLIF(COUNT(*), 0) AS sales_per_placed_order_paise
FROM analytics_basket_orders
GROUP BY basket_band;
