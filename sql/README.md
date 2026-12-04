# SQL review guide — Margin Atlas MySQL

**Dialect:** MySQL · **Database:** `margin_atlas` · **Data:** synthetic, fixed snapshot 30 September 2026 · **Scope:** eight tables, 30,000 orders and 60,209 item lines.

This folder contains **21 numbered SQL scripts**. The companion `python/` folder generates, validates, loads and exports the source data. The current twelve-page report also has a separate [Decision Studio SQL guide](https://github.com/vaishnavi05-byte/margin-atlas-mysql/blob/codex/decision-studio/sql/README.md) with ranking, calendar-spine and commerce diagnostics.

## Query and schema map

| Skill / business question | Files | What to inspect |
|---|---|---|
| Relational schema and integrity | [01_create_database.sql](01_create_database.sql) through [11_create_fact_marketing.sql](11_create_fact_marketing.sql) | Five dimensions, three facts, primary/foreign keys, date/channel grain and integer paise |
| Are product and customer loads valid? | [12_verify_products.sql](12_verify_products.sql), [13_verify_customers.sql](13_verify_customers.sql) | Expected counts, dimensions and loader validation |
| How is first purchase determined? | [14_update_customer_first_order_dates.sql](14_update_customer_first_order_dates.sql) | First purchase from delivered orders; update the customer dimension |
| Do order/line finances and marketing coverage reconcile? | [15_verify_database.sql](15_verify_database.sql) | CTE line roll-up, missing-reference checks, first-purchase comparison and full date/channel coverage |
| What does contribution mean? | [16_create_order_economics_view.sql](16_create_order_economics_view.sql) | Net sales, recovered inventory, fulfilment, payment fees and reverse logistics |
| How is daily/channel spend joined safely? | [17_create_daily_channel_economics_view.sql](17_create_daily_channel_economics_view.sql) | Compatible-grain aggregation; retain spend on zero-order days |
| Which channels and promotion periods differ? | [18_analyze_channel_performance.sql](18_analyze_channel_performance.sql), [19_analyze_promotion_periods.sql](19_analyze_promotion_periods.sql) | Financial comparisons and mature return denominators |
| Where do late deliveries and returns coincide? | [20_analyze_regional_delivery.sql](20_analyze_regional_delivery.sql) | Region/month grouping and observed associations |
| What is a fully observed 90-day repeat purchase? | [21_analyze_90_day_repeat_purchase.sql](21_analyze_90_day_repeat_purchase.sql) | Eligibility at cohort-month level; customer-weighted totals |

## Reproduction order

Follow the [README build-order table](../README.md#fresh-database-build-order): SQL 01–11; Python product/customer steps with SQL 12–13; Python order/marketing steps; SQL 14–17; Python 21 export; SQL 18–21. Numeric SQL order alone is insufficient because table population sits between schema and analytical queries.

Schema/view creation uses an appropriately privileged local MySQL account. Python prompts for the application account password and exports all eight reporting CSVs from one consistent snapshot. Do not put passwords into scripts. The schema/load statements modify the project database; review them before using an existing database.

## Defensible interview explanation

“I used MySQL dimensions and facts to reconcile order economics, retain daily/channel marketing spend, and analyze mature returns and complete-window customer cohorts. Python handled synthetic generation, cleaning and export; SQL defines the relational and analytical logic. The data is simulated, so findings are descriptive portfolio results.”

Explain one item-to-order reconciliation, one marketing-grain decision and one complete-cohort denominator directly from these files. See [architecture](../docs/architecture.md), [data dictionary](../docs/data-dictionary.md), [audit logs](../data/audit) and the [current report walkthrough](https://github.com/vaishnavi05-byte/margin-atlas-mysql/blob/codex/decision-studio/docs/interview-walkthrough.md).


## SQL-first implementation

[Read the new SQL implementation and MySQL execution guide](../docs/sql-first-analysis.md).
