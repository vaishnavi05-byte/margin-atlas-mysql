CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_segment_totals AS
SELECT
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
    SUM(scenario_return_base_paise) AS scenario_return_base_paise
FROM analytics_order_mart
GROUP BY segment_key, category, region;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_segment_intervals AS
WITH rates AS (
    SELECT
        t.*,
        CAST(mature_returns AS DECIMAL(28, 12)) / NULLIF(mature_orders, 0) AS return_rate,
        1.959963984540054 AS z
    FROM analytics_segment_totals AS t
), intervals AS (
    SELECT
        r.*,
        (return_rate + z * z / (2 * NULLIF(mature_orders, 0))) /
            (1 + z * z / NULLIF(mature_orders, 0)) AS wilson_center,
        z * SQRT(
            return_rate * (1 - return_rate) / NULLIF(mature_orders, 0) +
            z * z / (4 * NULLIF(mature_orders * mature_orders, 0))
        ) / (1 + z * z / NULLIF(mature_orders, 0)) AS wilson_radius
    FROM rates AS r
)
SELECT
    segment_key,
    category,
    region,
    orders,
    net_sales_paise,
    contribution_paise,
    negative_orders,
    negative_exposure_paise,
    mature_orders,
    mature_returns,
    scenario_return_base_paise,
    return_rate,
    CASE WHEN mature_orders > 0 THEN GREATEST(0, wilson_center - wilson_radius) END AS return_rate_low95,
    CASE WHEN mature_orders > 0 THEN LEAST(1, wilson_center + wilson_radius) END AS return_rate_high95
FROM intervals;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_decision_queue AS
WITH eligible_ranking AS (
    SELECT
        t.segment_key,
        ROW_NUMBER() OVER (ORDER BY t.negative_exposure_paise DESC, t.segment_key) AS priority_rank,
        DENSE_RANK() OVER (ORDER BY t.negative_exposure_paise DESC) AS tied_exposure_rank
    FROM analytics_segment_totals AS t
    CROSS JOIN analytics_snapshot AS s
    WHERE t.mature_orders >= s.minimum_mature_orders
), eligible_total AS (
    SELECT SUM(t.negative_exposure_paise) AS eligible_exposure_paise
    FROM analytics_segment_totals AS t
    CROSS JOIN analytics_snapshot AS s
    WHERE t.mature_orders >= s.minimum_mature_orders
), all_total AS (
    SELECT SUM(negative_exposure_paise) AS all_exposure_paise
    FROM analytics_segment_totals
)
SELECT
    t.*,
    CASE WHEN r.segment_key IS NULL THEN 0 ELSE 1 END AS sample_eligible,
    r.priority_rank,
    r.tied_exposure_rank,
    t.negative_exposure_paise / NULLIF(a.all_exposure_paise, 0) AS all_exposure_share,
    CASE WHEN r.segment_key IS NOT NULL THEN
        t.negative_exposure_paise / NULLIF(e.eligible_exposure_paise, 0)
    END AS eligible_exposure_share,
    SUM(CASE WHEN r.segment_key IS NOT NULL THEN t.negative_exposure_paise ELSE 0 END)
        OVER (ORDER BY CASE WHEN r.priority_rank IS NULL THEN 1 ELSE 0 END,
                       r.priority_rank, t.segment_key ROWS UNBOUNDED PRECEDING) /
        NULLIF(a.all_exposure_paise, 0) AS cumulative_all_exposure_share
FROM analytics_segment_intervals AS t
LEFT JOIN eligible_ranking AS r ON r.segment_key = t.segment_key
CROSS JOIN eligible_total AS e
CROSS JOIN all_total AS a;

-- Parameter grids are explicit assumptions, not observations or predictions.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_scenario_parameters AS
SELECT r.recovery_percent, c.cost_per_mature_order_paise
FROM (
    SELECT 0 AS recovery_percent UNION ALL SELECT 5 UNION ALL SELECT 10
    UNION ALL SELECT 15 UNION ALL SELECT 20 UNION ALL SELECT 25
    UNION ALL SELECT 30 UNION ALL SELECT 35 UNION ALL SELECT 40
) AS r
CROSS JOIN (
    SELECT 0 AS cost_per_mature_order_paise UNION ALL SELECT 500
    UNION ALL SELECT 1000 UNION ALL SELECT 2000 UNION ALL SELECT 5000
) AS c;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_segment_scenarios AS
SELECT
    q.segment_key,
    q.category,
    q.region,
    q.sample_eligible,
    q.priority_rank,
    q.mature_orders,
    q.scenario_return_base_paise,
    p.recovery_percent,
    p.cost_per_mature_order_paise,
    CAST(q.scenario_return_base_paise AS DECIMAL(24, 4)) * p.recovery_percent / 100 AS modeled_avoided_cost_paise,
    CAST(q.mature_orders AS DECIMAL(24, 4)) * p.cost_per_mature_order_paise AS modeled_intervention_cost_paise,
    CAST(q.scenario_return_base_paise AS DECIMAL(24, 4)) * p.recovery_percent / 100 -
        CAST(q.mature_orders AS DECIMAL(24, 4)) * p.cost_per_mature_order_paise AS modeled_net_change_paise,
    q.scenario_return_base_paise * p.recovery_percent /
        NULLIF(100 * q.mature_orders, 0) AS break_even_cost_per_mature_order_paise
FROM analytics_decision_queue AS q
CROSS JOIN analytics_scenario_parameters AS p;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW analytics_portfolio_scenarios AS
WITH totals AS (
    SELECT
        SUM(mature_orders) AS mature_orders,
        SUM(scenario_return_base_paise) AS scenario_return_base_paise
    FROM analytics_segment_totals
)
SELECT
    t.mature_orders,
    t.scenario_return_base_paise,
    p.recovery_percent,
    p.cost_per_mature_order_paise,
    CAST(t.scenario_return_base_paise AS DECIMAL(24, 4)) * p.recovery_percent / 100 AS modeled_avoided_cost_paise,
    CAST(t.mature_orders AS DECIMAL(24, 4)) * p.cost_per_mature_order_paise AS modeled_intervention_cost_paise,
    CAST(t.scenario_return_base_paise AS DECIMAL(24, 4)) * p.recovery_percent / 100 -
        CAST(t.mature_orders AS DECIMAL(24, 4)) * p.cost_per_mature_order_paise AS modeled_net_change_paise,
    t.scenario_return_base_paise * p.recovery_percent /
        NULLIF(100 * t.mature_orders, 0) AS break_even_cost_per_mature_order_paise
FROM totals AS t
CROSS JOIN analytics_scenario_parameters AS p;
