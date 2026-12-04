-- Cohort membership comes from delivered-outcome orders, not profile count.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_first_purchases AS
WITH ranked_orders AS (
    SELECT
        order_id,
        customer_id,
        order_date,
        delivered_date,
        ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_date, order_id) AS purchase_sequence
    FROM analytics_order_mart
    WHERE status = 'Delivered' AND delivered_date IS NOT NULL
)
SELECT
    customer_id,
    order_id AS first_order_id,
    order_date AS first_purchase_date,
    delivered_date AS first_delivery_date,
    DATE_FORMAT(order_date, '%Y-%m') AS cohort_month,
    DATE_ADD(order_date, INTERVAL 90 DAY) AS individual_window_end,
    DATE_ADD(LAST_DAY(order_date), INTERVAL 90 DAY) AS cohort_window_end
FROM ranked_orders
WHERE purchase_sequence = 1;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_cohort_customers AS
SELECT
    f.customer_id,
    f.first_order_id,
    f.first_purchase_date,
    f.cohort_month,
    f.individual_window_end,
    f.cohort_window_end,
    COALESCE(NULLIF(TRIM(c.region), ''), 'Unknown') AS region,
    c.acquisition_channel_id,
    h.channel AS acquisition_channel,
    MAX(CASE
        WHEN o.order_id <> f.first_order_id
         AND o.order_date >= f.first_purchase_date
         AND o.order_date < f.individual_window_end
         AND o.delivered_date < f.individual_window_end
        THEN 1 ELSE 0
    END) AS repeat_90d,
    SUM(CASE
        WHEN o.order_date >= f.first_purchase_date
         AND o.order_date < f.individual_window_end
         AND o.delivered_date < f.individual_window_end
        THEN 1 ELSE 0
    END) AS delivered_orders_90d,
    SUM(CASE
        WHEN o.order_date >= f.first_purchase_date
         AND o.order_date < f.individual_window_end
         AND o.delivered_date < f.individual_window_end
        THEN o.net_sales_paise ELSE 0
    END) AS observed_net_sales_90d_paise,
    SUM(CASE
        WHEN o.order_date >= f.first_purchase_date
         AND o.order_date < f.individual_window_end
         AND o.delivered_date < f.individual_window_end
        THEN o.contribution_before_marketing_paise ELSE 0
    END) AS observed_contribution_90d_paise
FROM analytics_first_purchases AS f
JOIN dim_customer AS c ON c.customer_id = f.customer_id
JOIN dim_channel AS h ON h.channel_id = c.acquisition_channel_id
JOIN analytics_order_mart AS o ON o.customer_id = f.customer_id
CROSS JOIN analytics_snapshot AS s
WHERE o.status = 'Delivered'
  AND o.delivered_date IS NOT NULL
  AND f.cohort_window_end <= s.snapshot_date
GROUP BY
    f.customer_id, f.first_order_id, f.first_purchase_date, f.cohort_month,
    f.individual_window_end, f.cohort_window_end,
    COALESCE(NULLIF(TRIM(c.region), ''), 'Unknown'),
    c.acquisition_channel_id, h.channel;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_cohort_summary AS
SELECT
    cohort_month,
    COUNT(*) AS eligible_customers,
    SUM(repeat_90d) AS repeat_customers,
    SUM(repeat_90d) / NULLIF(COUNT(*), 0) AS repeat_rate,
    SUM(delivered_orders_90d) AS observed_orders_90d,
    SUM(observed_net_sales_90d_paise) AS observed_net_sales_90d_paise,
    SUM(observed_contribution_90d_paise) AS observed_contribution_90d_paise,
    SUM(observed_net_sales_90d_paise) / NULLIF(COUNT(*), 0) AS observed_sales_90d_per_customer_paise
FROM analytics_cohort_customers
GROUP BY cohort_month;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_cohort_region AS
SELECT
    cohort_month,
    region,
    COUNT(*) AS eligible_customers,
    SUM(repeat_90d) AS repeat_customers,
    SUM(repeat_90d) / NULLIF(COUNT(*), 0) AS repeat_rate,
    SUM(observed_net_sales_90d_paise) AS observed_net_sales_90d_paise,
    SUM(observed_contribution_90d_paise) AS observed_contribution_90d_paise
FROM analytics_cohort_customers
GROUP BY cohort_month, region;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_customer_profile AS
WITH delivered AS (
    SELECT
        customer_id,
        MIN(order_date) AS first_purchase_date,
        MAX(order_date) AS latest_purchase_date,
        COUNT(*) AS delivered_orders,
        COUNT(DISTINCT purchase_month) AS active_purchase_months,
        SUM(net_sales_paise) AS net_sales_paise,
        SUM(contribution_before_marketing_paise) AS contribution_paise,
        SUM(negative_exposure_paise) AS negative_exposure_paise,
        SUM(return_mature) AS mature_orders,
        SUM(mature_return) AS mature_returns
    FROM analytics_order_mart
    WHERE status = 'Delivered' AND delivered_date IS NOT NULL
    GROUP BY customer_id
)
SELECT
    c.customer_id,
    COALESCE(NULLIF(TRIM(c.region), ''), 'Unknown') AS region,
    c.city_tier,
    h.channel AS acquisition_channel,
    d.first_purchase_date,
    d.latest_purchase_date,
    DATEDIFF(s.snapshot_date, d.latest_purchase_date) AS days_since_purchase,
    COALESCE(d.delivered_orders, 0) AS delivered_orders,
    COALESCE(d.active_purchase_months, 0) AS active_purchase_months,
    COALESCE(d.net_sales_paise, 0) AS net_sales_paise,
    COALESCE(d.contribution_paise, 0) AS contribution_paise,
    COALESCE(d.negative_exposure_paise, 0) AS negative_exposure_paise,
    COALESCE(d.mature_orders, 0) AS mature_orders,
    COALESCE(d.mature_returns, 0) AS mature_returns,
    d.mature_returns / NULLIF(d.mature_orders, 0) AS mature_return_rate,
    CASE
        WHEN d.customer_id IS NULL THEN 'No delivered purchase'
        WHEN d.delivered_orders = 1 THEN 'One delivered order'
        ELSE 'Multiple delivered orders'
    END AS purchase_history_band,
    CASE
        WHEN d.customer_id IS NULL THEN 'No delivered purchase'
        WHEN DATEDIFF(s.snapshot_date, d.latest_purchase_date) <= 30 THEN '0-30 days'
        WHEN DATEDIFF(s.snapshot_date, d.latest_purchase_date) <= 90 THEN '31-90 days'
        WHEN DATEDIFF(s.snapshot_date, d.latest_purchase_date) <= 180 THEN '91-180 days'
        ELSE 'Over 180 days'
    END AS observed_recency_band
FROM dim_customer AS c
JOIN dim_channel AS h ON h.channel_id = c.acquisition_channel_id
LEFT JOIN delivered AS d ON d.customer_id = c.customer_id
CROSS JOIN analytics_snapshot AS s;

-- Descriptive repeat intervals use deterministic sequencing for same-day orders.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_repeat_intervals AS
WITH sequenced AS (
    SELECT
        order_id,
        customer_id,
        order_date,
        net_sales_paise,
        LAG(order_date) OVER (PARTITION BY customer_id ORDER BY order_date, order_id) AS previous_purchase_date,
        ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_date, order_id) AS purchase_sequence
    FROM analytics_order_mart
    WHERE status = 'Delivered' AND delivered_date IS NOT NULL
)
SELECT
    order_id,
    customer_id,
    purchase_sequence,
    previous_purchase_date,
    order_date,
    DATEDIFF(order_date, previous_purchase_date) AS days_between_purchases,
    net_sales_paise
FROM sequenced
WHERE previous_purchase_date IS NOT NULL;
