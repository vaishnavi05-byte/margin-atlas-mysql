-- These assertions intentionally target the committed September 2026 snapshot.
-- A new dataset must update its expected fingerprint and contracts explicitly.
DROP PROCEDURE IF EXISTS analytics_assert_snapshot;
DELIMITER $$
CREATE PROCEDURE analytics_assert_snapshot()
SQL SECURITY INVOKER
BEGIN
    IF EXISTS (SELECT 1 FROM analytics_failed_contracts) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Source quality or SQL reconciliation contract failed';
    END IF;
    IF (SELECT COUNT(*) FROM analytics_order_mart) <> 30000 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected 30000 unique order observations';
    END IF;
    IF (SELECT COUNT(*) FROM analytics_item_mart) <> 60209 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected 60209 line observations';
    END IF;
    IF (SELECT SUM(net_sales_paise) FROM analytics_order_mart) <> 14262289300 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Net sales differs from the independently audited snapshot';
    END IF;
    IF (SELECT SUM(contribution_before_marketing_paise) FROM analytics_order_mart) <> 6130249737 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Contribution differs from the independently audited snapshot';
    END IF;
    IF (SELECT SUM(negative_exposure_paise) FROM analytics_order_mart) <> 469991163 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Loss-only exposure differs from independent evidence';
    END IF;
    IF (SELECT SUM(mature_orders) FROM analytics_segment_totals) <> 26301 OR
       (SELECT SUM(mature_returns) FROM analytics_segment_totals) <> 3143 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mature return numerator or denominator mismatch';
    END IF;
    IF (SELECT SUM(marketing_paise) FROM analytics_day_channel) <> 353446075 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Marketing spend was lost or duplicated';
    END IF;
    IF (SELECT COUNT(*) FROM analytics_day_channel) <> 3190 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected complete 638-day by five-channel calendar';
    END IF;
    IF (SELECT COUNT(*) FROM analytics_cohort_customers) <> 6809 OR
       (SELECT SUM(repeat_90d) FROM analytics_cohort_customers) <> 3410 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Complete-window cohort customers or repeats mismatch';
    END IF;
    IF (SELECT SUM(recognized_units) FROM analytics_item_mart) <> 70630 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Recognized units disagree with native product checks';
    END IF;
    IF (SELECT COUNT(*) FROM analytics_decision_queue WHERE sample_eligible = 1) <> 25 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Eligible segment count mismatch';
    END IF;
    IF EXISTS (
        SELECT 1 FROM analytics_decision_queue
        WHERE (sample_eligible = 0 AND priority_rank IS NOT NULL)
           OR (mature_orders > 0 AND (return_rate_low95 > return_rate OR return_rate_high95 < return_rate))
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ranking eligibility or Wilson interval boundary failed';
    END IF;
    IF ABS((SELECT modeled_net_change_paise FROM analytics_portfolio_scenarios
            WHERE recovery_percent = 15 AND cost_per_mature_order_paise = 1000) - 158615660.4) > 0.001 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Scenario does not reconcile to independent fixed-demand calculation';
    END IF;
    IF (SELECT modeled_net_change_paise FROM analytics_portfolio_scenarios
        WHERE recovery_percent = 0 AND cost_per_mature_order_paise = 1000) <> -26301000 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Zero avoidance must retain the full intervention cost';
    END IF;
END$$
DELIMITER ;
CALL analytics_assert_snapshot();
