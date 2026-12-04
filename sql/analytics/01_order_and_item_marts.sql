-- MySQL 8+. Select the project database before applying these views.
-- Read-only source contract: vw_order_economics and the eight original tables.
-- New views use a separate analytics_ namespace; source tables are never updated.

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_snapshot AS
SELECT
    CAST('2026-09-30' AS DATE) AS snapshot_date,
    30 AS return_window_days,
    90 AS repeat_window_days,
    100 AS minimum_mature_orders;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_order_mart AS
SELECT
    o.order_id,
    o.customer_id,
    o.category_id,
    o.channel_id,
    o.order_date,
    CAST(DATE_FORMAT(o.order_date, '%Y-%m-01') AS DATE) AS month_start,
    DATE_FORMAT(o.order_date, '%Y-%m') AS purchase_month,
    o.promised_date,
    o.delivered_date,
    o.status,
    o.payment_method,
    c.category,
    h.channel,
    COALESCE(NULLIF(TRIM(u.region), ''), 'Unknown') AS region,
    u.city_tier,
    CONCAT(o.category_id, '|', COALESCE(NULLIF(TRIM(u.region), ''), 'Unknown')) AS segment_key,
    o.gross_paise,
    o.discount_paise,
    o.refund_paise,
    o.cogs_paise,
    o.recovered_inventory_paise,
    o.fulfilment_paise,
    o.payment_fee_paise,
    o.reverse_logistics_paise,
    o.net_sales_paise,
    o.net_product_cost_paise,
    o.contribution_before_marketing_paise,
    o.gross_paise - o.discount_paise AS sales_before_refund_paise,
    o.fulfilment_paise + o.payment_fee_paise + o.reverse_logistics_paise AS service_cost_paise,
    o.return_flag,
    o.delivery_eligible,
    o.late_flag,
    o.return_mature,
    o.new_customer,
    CASE WHEN o.status = 'Delivered' THEN 1 ELSE 0 END AS delivered_order,
    CASE WHEN o.status IN ('Delivered', 'In transit') THEN 1 ELSE 0 END AS shipped_order,
    CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END AS cancelled_order,
    CASE WHEN o.contribution_before_marketing_paise < 0 THEN 1 ELSE 0 END AS negative_order,
    GREATEST(-o.contribution_before_marketing_paise, 0) AS negative_exposure_paise,
    o.return_mature * o.return_flag AS mature_return,
    o.return_mature * o.late_flag AS mature_late_order,
    CASE
        WHEN o.return_mature = 1 AND o.return_flag = 1 THEN
            GREATEST(o.refund_paise - o.recovered_inventory_paise + o.reverse_logistics_paise, 0)
        ELSE 0
    END AS scenario_return_base_paise,
    CASE WHEN o.delivery_eligible = 1 THEN DATEDIFF(o.delivered_date, o.order_date) END AS delivery_days,
    CASE WHEN o.delivery_eligible = 1 THEN DATEDIFF(o.delivered_date, o.promised_date) END AS promise_variance_days,
    CASE
        WHEN o.gross_paise = 0 THEN 'No recognized sales'
        WHEN o.discount_paise = 0 THEN '0%'
        WHEN o.discount_paise * 100 <= o.gross_paise * 10 THEN '1-10%'
        WHEN o.discount_paise * 100 <= o.gross_paise * 20 THEN '11-20%'
        WHEN o.discount_paise * 100 <= o.gross_paise * 30 THEN '21-30%'
        ELSE 'Above 30%'
    END AS discount_band,
    CASE
        WHEN o.gross_paise = 0 THEN 5
        WHEN o.discount_paise = 0 THEN 0
        WHEN o.discount_paise * 100 <= o.gross_paise * 10 THEN 1
        WHEN o.discount_paise * 100 <= o.gross_paise * 20 THEN 2
        WHEN o.discount_paise * 100 <= o.gross_paise * 30 THEN 3
        ELSE 4
    END AS discount_band_sort
FROM vw_order_economics AS o
JOIN dim_customer AS u ON u.customer_id = o.customer_id
JOIN dim_category AS c ON c.category_id = o.category_id
JOIN dim_channel AS h ON h.channel_id = o.channel_id;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_item_mart AS
SELECT
    i.line_id,
    i.order_id,
    i.product_id,
    p.product,
    p.category_id AS product_category_id,
    o.category,
    o.region,
    o.channel,
    o.order_date,
    o.purchase_month,
    o.status,
    o.delivery_eligible,
    i.quantity AS source_quantity,
    i.quantity * o.delivery_eligible AS recognized_units,
    i.gross_paise,
    i.discount_paise,
    i.cogs_paise,
    i.gross_paise - i.discount_paise AS merchandise_sales_paise,
    i.gross_paise - i.discount_paise - i.cogs_paise AS merchandise_margin_paise
FROM fact_order_items AS i
JOIN analytics_order_mart AS o ON o.order_id = i.order_id
JOIN dim_product AS p ON p.product_id = i.product_id;

-- Product economics deliberately stop before refunds and shared order costs.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_product_summary AS
SELECT
    p.product_id,
    p.product,
    p.category_id,
    c.category,
    COUNT(i.line_id) AS source_lines,
    COALESCE(SUM(i.source_quantity), 0) AS source_units,
    COALESCE(SUM(i.recognized_units), 0) AS recognized_units,
    COUNT(DISTINCT CASE WHEN i.delivery_eligible = 1 THEN i.order_id END) AS delivered_item_orders,
    COALESCE(SUM(i.merchandise_sales_paise), 0) AS merchandise_sales_paise,
    COALESCE(SUM(i.cogs_paise), 0) AS item_cogs_paise,
    COALESCE(SUM(i.merchandise_margin_paise), 0) AS merchandise_margin_paise,
    SUM(i.merchandise_margin_paise) / NULLIF(SUM(i.merchandise_sales_paise), 0) AS merchandise_margin_rate,
    SUM(i.recognized_units) /
        NULLIF(COUNT(DISTINCT CASE WHEN i.delivery_eligible = 1 THEN i.order_id END), 0) AS units_per_item_order
FROM dim_product AS p
JOIN dim_category AS c ON c.category_id = p.category_id
LEFT JOIN analytics_item_mart AS i ON i.product_id = p.product_id
GROUP BY p.product_id, p.product, p.category_id, c.category;

-- Aggregate lines before joining to the order fact; order money is counted once.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_basket_orders AS
WITH item_totals AS (
    SELECT
        order_id,
        COUNT(*) AS item_lines,
        COUNT(DISTINCT product_id) AS distinct_products,
        SUM(source_quantity) AS source_units,
        SUM(recognized_units) AS recognized_units,
        SUM(merchandise_sales_paise) AS merchandise_sales_paise,
        SUM(merchandise_margin_paise) AS merchandise_margin_paise
    FROM analytics_item_mart
    GROUP BY order_id
)
SELECT
    o.order_id,
    o.purchase_month,
    o.channel,
    o.region,
    o.status,
    o.delivery_eligible,
    o.return_mature,
    o.mature_return,
    o.net_sales_paise,
    o.contribution_before_marketing_paise,
    t.item_lines,
    t.distinct_products,
    t.source_units,
    t.recognized_units,
    t.merchandise_sales_paise,
    t.merchandise_margin_paise,
    CASE
        WHEN t.source_units = 1 THEN '1 unit'
        WHEN t.source_units = 2 THEN '2 units'
        WHEN t.source_units <= 4 THEN '3-4 units'
        ELSE '5+ units'
    END AS basket_band
FROM analytics_order_mart AS o
JOIN item_totals AS t ON t.order_id = o.order_id;
