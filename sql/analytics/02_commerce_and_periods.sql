-- Independent SQL marts retain the full calendar and marketing's own grain.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_day_channel AS
WITH commerce AS (
    SELECT
        order_date,
        channel_id,
        COUNT(*) AS orders,
        SUM(delivered_order) AS delivered_orders,
        SUM(shipped_order) AS shipped_orders,
        SUM(cancelled_order) AS cancelled_orders,
        SUM(gross_paise) AS gross_paise,
        SUM(discount_paise) AS discount_paise,
        SUM(refund_paise) AS refund_paise,
        SUM(net_sales_paise) AS net_sales_paise,
        SUM(contribution_before_marketing_paise) AS contribution_paise,
        SUM(service_cost_paise) AS service_cost_paise,
        SUM(negative_order) AS negative_orders,
        SUM(negative_exposure_paise) AS negative_exposure_paise,
        SUM(return_mature) AS mature_orders,
        SUM(mature_return) AS mature_returns
    FROM analytics_order_mart
    GROUP BY order_date, channel_id
)
SELECT
    d.`date` AS calendar_date,
    d.`month` AS purchase_month,
    h.channel_id,
    h.channel,
    COALESCE(c.orders, 0) AS orders,
    COALESCE(c.delivered_orders, 0) AS delivered_orders,
    COALESCE(c.shipped_orders, 0) AS shipped_orders,
    COALESCE(c.cancelled_orders, 0) AS cancelled_orders,
    COALESCE(c.gross_paise, 0) AS gross_paise,
    COALESCE(c.discount_paise, 0) AS discount_paise,
    COALESCE(c.refund_paise, 0) AS refund_paise,
    COALESCE(c.net_sales_paise, 0) AS net_sales_paise,
    COALESCE(c.contribution_paise, 0) AS contribution_paise,
    COALESCE(c.service_cost_paise, 0) AS service_cost_paise,
    COALESCE(c.negative_orders, 0) AS negative_orders,
    COALESCE(c.negative_exposure_paise, 0) AS negative_exposure_paise,
    COALESCE(c.mature_orders, 0) AS mature_orders,
    COALESCE(c.mature_returns, 0) AS mature_returns,
    COALESCE(m.spend_paise, 0) AS marketing_paise,
    COALESCE(c.contribution_paise, 0) - COALESCE(m.spend_paise, 0) AS after_marketing_paise,
    CASE WHEN m.`date` IS NULL THEN 1 ELSE 0 END AS missing_marketing_record
FROM dim_date AS d
CROSS JOIN dim_channel AS h
LEFT JOIN commerce AS c ON c.order_date = d.`date` AND c.channel_id = h.channel_id
LEFT JOIN fact_marketing AS m ON m.`date` = d.`date` AND m.channel_id = h.channel_id;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_channel_summary AS
SELECT
    channel_id,
    channel,
    SUM(orders) AS orders,
    SUM(delivered_orders) AS delivered_orders,
    SUM(net_sales_paise) AS net_sales_paise,
    SUM(contribution_paise) AS contribution_paise,
    SUM(marketing_paise) AS marketing_paise,
    SUM(after_marketing_paise) AS after_marketing_paise,
    SUM(after_marketing_paise) / NULLIF(SUM(net_sales_paise), 0) AS after_marketing_margin,
    SUM(marketing_paise) / NULLIF(SUM(orders), 0) AS marketing_paise_per_placed_order,
    SUM(mature_returns) / NULLIF(SUM(mature_orders), 0) AS mature_return_rate,
    SUM(negative_exposure_paise) AS negative_exposure_paise
FROM analytics_day_channel
GROUP BY channel_id, channel;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_monthly_commerce AS
SELECT
    purchase_month,
    SUM(orders) AS orders,
    SUM(delivered_orders) AS delivered_orders,
    SUM(shipped_orders) AS shipped_orders,
    SUM(cancelled_orders) AS cancelled_orders,
    SUM(gross_paise) AS gross_paise,
    SUM(discount_paise) AS discount_paise,
    SUM(refund_paise) AS refund_paise,
    SUM(net_sales_paise) AS net_sales_paise,
    SUM(contribution_paise) AS contribution_paise,
    SUM(service_cost_paise) AS service_cost_paise,
    SUM(marketing_paise) AS marketing_paise,
    SUM(after_marketing_paise) AS after_marketing_paise,
    SUM(negative_orders) AS negative_orders,
    SUM(negative_exposure_paise) AS negative_exposure_paise,
    SUM(mature_orders) AS mature_orders,
    SUM(mature_returns) AS mature_returns,
    SUM(mature_returns) / NULLIF(SUM(mature_orders), 0) AS mature_return_rate
FROM analytics_day_channel
GROUP BY purchase_month;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_monthly_changes AS
WITH previous_period AS (
    SELECT
        m.*,
        LAG(orders) OVER (ORDER BY purchase_month) AS previous_orders,
        LAG(net_sales_paise) OVER (ORDER BY purchase_month) AS previous_sales_paise,
        LAG(contribution_paise) OVER (ORDER BY purchase_month) AS previous_contribution_paise,
        LAG(after_marketing_paise) OVER (ORDER BY purchase_month) AS previous_after_marketing_paise,
        LAG(net_sales_paise, 12) OVER (ORDER BY purchase_month) AS year_ago_sales_paise
    FROM analytics_monthly_commerce AS m
)
SELECT
    p.*,
    orders - previous_orders AS order_change,
    net_sales_paise - previous_sales_paise AS sales_change_paise,
    contribution_paise - previous_contribution_paise AS contribution_change_paise,
    after_marketing_paise - previous_after_marketing_paise AS after_marketing_change_paise,
    (net_sales_paise - previous_sales_paise) / NULLIF(previous_sales_paise, 0) AS sales_growth_rate,
    (net_sales_paise - year_ago_sales_paise) / NULLIF(year_ago_sales_paise, 0) AS year_on_year_sales_rate
FROM previous_period AS p;

-- Category/region reporting has no marketing column: no unsupported allocation.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_segment_months AS
SELECT
    purchase_month,
    segment_key,
    category,
    region,
    COUNT(*) AS orders,
    SUM(net_sales_paise) AS net_sales_paise,
    SUM(contribution_before_marketing_paise) AS contribution_paise,
    SUM(negative_order) AS negative_orders,
    SUM(negative_exposure_paise) AS negative_exposure_paise,
    SUM(return_mature) AS mature_orders,
    SUM(mature_return) AS mature_returns,
    SUM(mature_return) / NULLIF(SUM(return_mature), 0) AS mature_return_rate
FROM analytics_order_mart
GROUP BY purchase_month, segment_key, category, region;

-- An explicit month pair can be selected from the all-pairs comparison view.
-- Other dimensions belong in the source filter before aggregation, never after
-- summing independently calculated rates.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_period_pairs AS
SELECT
    b.purchase_month AS baseline_month,
    c.purchase_month AS comparison_month,
    b.orders AS baseline_orders,
    c.orders AS comparison_orders,
    c.orders - b.orders AS order_change,
    b.net_sales_paise AS baseline_sales_paise,
    c.net_sales_paise AS comparison_sales_paise,
    c.net_sales_paise - b.net_sales_paise AS sales_change_paise,
    (c.net_sales_paise - b.net_sales_paise) / NULLIF(b.net_sales_paise, 0) AS sales_growth_rate,
    b.contribution_paise AS baseline_contribution_paise,
    c.contribution_paise AS comparison_contribution_paise,
    c.contribution_paise - b.contribution_paise AS contribution_change_paise,
    b.after_marketing_paise AS baseline_after_marketing_paise,
    c.after_marketing_paise AS comparison_after_marketing_paise
FROM analytics_monthly_commerce AS b
CROSS JOIN analytics_monthly_commerce AS c;
