# SQL-first analysis layer

The SQL implementation independently prepares order/item marts, calendar/channel economics, complete-window cohorts, descriptive service/return diagnostics, segment rankings and scenario sensitivity. Python generation, validation, notebooks and report-authoring tools remain available and fully counted in GitHub language statistics. No Python is relabelled or excluded.

## Execute on an existing project database

Select the database containing the eight original tables and `vw_order_economics`: `margin_atlas` on the main branch or `decision_studio` for the native suite. Use a local MySQL account with permission to create views and the assertion procedure.

Run `sql/analytics/01_` through `06_` in numeric order. Then run `08_snapshot_assertions.sql`. A successful call produces no error. Run the SELECTs in `07_business_review.sql` individually to investigate business outputs. In MySQL Workbench, use the selected default schema; in the CLI, pass `--database=YOUR_PROJECT_DATABASE`. New object names begin with `analytics_`; no source table is changed. Reapplying the layer replaces only these analytical views and its assertion procedure.

| File | Implementation |
|---|---|
| 01_order_and_item_marts.sql | Declared grains, exact money, order flags, discount bands, item merchandise economics and basket roll-up |
| 02_commerce_and_periods.sql | Complete day/channel spine, retained marketing spend, monthly changes and independent period pairs |
| 03_customer_cohorts.sql | Deterministic first purchases, complete 90-day cohort windows, customer-weighted rates and observed repeat intervals |
| 04_service_and_returns.sql | Payment/status costs, promotion diagnostics, mature rates and a reconciled financial bridge |
| 05_decision_and_sensitivity.sql | Exclusive segment exposure, sample guards, Wilson intervals and fixed-demand cost sensitivity |
| 06_quality_contracts.sql | Key/reference/date/money checks and source-to-mart reconciliations |
| 07_business_review.sql | Fourteen executable investigation questions, including traceable order evidence |
| 08_snapshot_assertions.sql | Fail-fast expected totals and boundary conditions for the committed snapshot |

## Automated execution

The **Execute SQL analytics** GitHub Actions workflow uses MySQL 8.4 in an isolated service container. It loads the committed snapshot with `sql/tests/load_snapshot.sql`, applies the SQL layer, executes the assertions, injects a deliberate financial mismatch in a transaction, requires rejection, and verifies rollback. Its TSV artifact contains actual SQL results. This workflow runs MySQL; the separate native-report workflow checks saved DAX evidence.

`load_snapshot.sql` is a test loader for a new empty database, not an upgrade script for an existing database. It expects a `fixture/` directory containing the eight source CSVs with their committed CRLF line endings. It creates a reporting-equivalent fixture from those exports rather than claiming to regenerate the original business data.

## Verification and interview use

[Executed SQL evidence](sql-first-validation.json) records an isolated local MySQL run. The new order mart was compared field by field with all 30,000 existing Power BI order exports; all 6,809 cohort customers, all segment ranks/intervals, and all 60 products were checked against independent evidence. Frozen contracts also check net sales, contribution, marketing, units and scenario boundaries. New SQL deliberately rejects corrupt input; it does not repair it silently.

The analytical SQL supplies an independently executable backend. Existing PBIX files, native visuals, DAX, Excel assets, screenshots and imported snapshot CSVs are preserved. The report still opens from its existing imported snapshot; connecting a report directly to these MySQL views is an optional deployment choice, not a claimed change to the saved dashboards.

Money remains integer paise until presentation. Marketing stays at day/channel grain. Product merchandise margin excludes shared order costs and refunds. Observed recency is not a fitted churn model, and scenario gains are hypothetical rather than realized savings. Use `analytics_failed_contracts` before interpreting any business result.
