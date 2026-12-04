-- Run individual SELECT statements after applying views 01 through 06.
-- SQL outputs are independent of the Python implementation and native report.

-- 1. Reconcile the executive economic result without a one-to-many money join.
SELECT
    SUM(orders) AS orders,
    SUM(net_sales_paise) / 100 AS net_sales_inr,
    SUM(contribution_paise) / 100 AS contribution_before_marketing_inr,
    SUM(marketing_paise) / 100 AS marketing_inr,
    SUM(after_marketing_paise) / 100 AS contribution_after_marketing_inr,
    SUM(after_marketing_paise) / NULLIF(SUM(net_sales_paise), 0) AS after_marketing_margin,
    SUM(mature_returns) / NULLIF(SUM(mature_orders), 0) AS mature_return_rate
FROM analytics_monthly_commerce;

-- 2. Inspect month change with missing calendar periods retained.
SELECT
    purchase_month,
    orders,
    net_sales_paise / 100 AS net_sales_inr,
    sales_change_paise / 100 AS sales_change_inr,
    sales_growth_rate,
    year_on_year_sales_rate,
    after_marketing_paise / 100 AS contribution_after_marketing_inr
FROM analytics_monthly_changes
ORDER BY purchase_month;

-- 3. Choose independent baseline and comparison months, matching the current
-- report's default August versus September 2026 comparison at full scope.
SELECT
    baseline_month,
    comparison_month,
    baseline_orders,
    comparison_orders,
    baseline_sales_paise / 100 AS baseline_sales_inr,
    comparison_sales_paise / 100 AS comparison_sales_inr,
    sales_change_paise / 100 AS sales_change_inr,
    sales_growth_rate,
    contribution_change_paise / 100 AS contribution_change_inr
FROM analytics_period_pairs
WHERE baseline_month = '2026-08' AND comparison_month = '2026-09';

-- 4. Rank non-overlapping loss exposure after applying the maturity sample.
SELECT
    priority_rank,
    category,
    region,
    orders,
    mature_orders,
    negative_orders,
    negative_exposure_paise / 100 AS negative_exposure_inr,
    contribution_paise / 100 AS net_segment_contribution_inr,
    return_rate,
    return_rate_low95,
    return_rate_high95,
    all_exposure_share,
    cumulative_all_exposure_share
FROM analytics_decision_queue
WHERE sample_eligible = 1
ORDER BY priority_rank;

-- 5. Quantify top-five concentration using a single all-segment denominator.
SELECT
    SUM(CASE WHEN priority_rank <= 5 THEN negative_exposure_paise ELSE 0 END) /
        NULLIF(SUM(negative_exposure_paise), 0) AS top_five_all_exposure_share,
    SUM(CASE WHEN priority_rank <= 5 THEN negative_exposure_paise ELSE 0 END) / 100 AS top_five_exposure_inr
FROM analytics_decision_queue;

-- 6. Show observed channel economics without arbitrary product attribution.
SELECT
    channel,
    orders,
    net_sales_paise / 100 AS net_sales_inr,
    marketing_paise / 100 AS marketing_inr,
    after_marketing_paise / 100 AS after_marketing_contribution_inr,
    after_marketing_margin,
    marketing_paise_per_placed_order / 100 AS marketing_per_placed_order_inr
FROM analytics_channel_summary
ORDER BY after_marketing_paise DESC;

-- 7. Compare promotion groups as descriptive segments, not treatment effects.
SELECT
    discount_band,
    orders,
    weighted_discount_rate,
    contribution_paise / 100 AS contribution_inr,
    contribution_per_placed_order_paise / 100 AS contribution_per_placed_order_inr,
    mature_orders,
    mature_returns,
    mature_return_rate
FROM analytics_discount_summary
ORDER BY discount_band_sort;

-- 8. Separate service-cost denominators for shipped and delivered orders.
SELECT
    payment_method,
    status,
    orders,
    shipped_orders,
    delivered_orders,
    service_cost_paise / 100 AS service_cost_inr,
    fulfilment_per_shipped_order_paise / 100 AS fulfilment_per_shipped_order_inr,
    fee_per_delivered_order_paise / 100 AS fee_per_delivered_order_inr
FROM analytics_payment_status
ORDER BY payment_method, status;

-- 9. Cohort totals must be weighted by eligible customer counts.
SELECT
    cohort_month,
    eligible_customers,
    repeat_customers,
    repeat_rate,
    observed_orders_90d,
    observed_net_sales_90d_paise / 100 AS observed_sales_90d_inr
FROM analytics_cohort_summary
ORDER BY cohort_month;

-- 10. Recency is an observed time interval; it is not a fitted churn score.
SELECT
    observed_recency_band,
    COUNT(*) AS customer_profiles,
    SUM(delivered_orders) AS delivered_orders,
    SUM(net_sales_paise) / 100 AS observed_net_sales_inr,
    SUM(contribution_paise) / 100 AS observed_contribution_inr
FROM analytics_customer_profile
GROUP BY observed_recency_band
ORDER BY customer_profiles DESC;

-- 11. Merchandise margin excludes product refunds and shared order costs.
SELECT
    product_id,
    product,
    category,
    recognized_units,
    delivered_item_orders,
    merchandise_sales_paise / 100 AS sales_before_refund_inr,
    merchandise_margin_paise / 100 AS merchandise_margin_inr,
    merchandise_margin_rate
FROM analytics_product_summary
ORDER BY merchandise_sales_paise DESC, product_id;

-- 12. The 15% / INR 10 scenario keeps demand fixed and charges every mature
-- order. Zero avoidance still incurs the intervention cost.
SELECT
    recovery_percent,
    cost_per_mature_order_paise / 100 AS cost_per_mature_order_inr,
    mature_orders,
    modeled_avoided_cost_paise / 100 AS modeled_avoided_cost_inr,
    modeled_intervention_cost_paise / 100 AS modeled_intervention_cost_inr,
    modeled_net_change_paise / 100 AS modeled_net_change_inr,
    break_even_cost_per_mature_order_paise / 100 AS break_even_cost_inr
FROM analytics_portfolio_scenarios
WHERE recovery_percent IN (0, 15, 40) AND cost_per_mature_order_paise = 1000
ORDER BY recovery_percent;

-- 13. Follow the leading eligible segment into the actual order evidence.
SELECT
    o.order_id,
    o.order_date,
    o.status,
    o.category,
    o.region,
    o.refund_paise,
    o.recovered_inventory_paise,
    o.reverse_logistics_paise,
    o.contribution_before_marketing_paise,
    o.negative_exposure_paise
FROM analytics_order_mart AS o
JOIN analytics_decision_queue AS q ON q.segment_key = o.segment_key
WHERE q.priority_rank = 1 AND o.negative_order = 1
ORDER BY o.negative_exposure_paise DESC, o.order_id;

-- 14. Every contract must pass before interpreting the business outputs.
SELECT check_name, difference
FROM analytics_failed_contracts
ORDER BY check_name;
