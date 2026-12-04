# Data architecture and analytical model

Current release: **12 report pages, 73 DAX measures and 18 business/control tables**. Four additional Desktop-generated date definitions are retained in the editable model. The current artifact is `powerbi/MarginAtlasDecisionStudio_Premium.pbix`.

## End-to-end pipeline

```mermaid
flowchart LR
  A["8 synthetic MySQL CSV exports"] --> B["Python source and accounting audit"]
  B --> C["Enriched order, item and cohort CSVs"]
  B --> D["MySQL 8 tables, views and diagnostics"]
  C --> E["Power Query import and TMDL semantic model"]
  E --> F["73 DAX measures and 12 Power BI pages"]
  A --> G["Independent pandas notebooks"]
  D --> H["SQL, Python and native DAX reconciliation"]
  G --> H
  F --> H
```

The MySQL and Python paths independently analyze the same snapshot. The report imports **CSV exports**, rather than querying a live MySQL service. Orders, items and marketing retain separate grains to prevent duplicated revenue or invented cost attribution.

| Layer | Implementation | Output / responsibility |
|---|---|---|
| Source snapshot | `data/source/` | Eight synthetic exports from the earlier MySQL project |
| Validation | `src/audit_source.py`, `src/build_decisions.py` | Unique keys, foreign keys, date/status flags, item-to-order financial reconciliation and complete date/channel marketing coverage |
| Transformation | `src/build_decisions.py`, `src/commerce_metrics.py` | Enriched orders/items, exclusive segments, complete-window customer cohorts and audit summaries |
| SQL analysis | `scripts/prepare_mysql.py`, `sql/` | Reproducible MySQL schema/load and diagnostic queries; SQL results checked against Python |
| Independent analysis | `notebooks/`, `scripts/analyze_*.py` | pandas investigation and reconciliation |
| BI ingestion | `data/powerbi/`, model `DataFolder` parameter | Local CSV import through Power Query; money remains integer paise |
| Semantic/report layer | TMDL, PBIR, PBIP and PBIX under `powerbi/` | Typed model, DAX measures, filters, drillthrough, scenarios and period comparisons |
| Verification | `tests/`, `scripts/verify_*`, `docs/*validation.json` | Regression checks and saved results from the native Desktop engine |

## Power BI relationships

The following diagram shows business relationships, with **one-to-many** cardinality. Dimensions filter facts in one direction. The table names match the TMDL source.

```mermaid
erDiagram
  DimDate ||--o{ FactOrders : order_date
  DimDate ||--o{ FactMarketing : date
  DimCustomer ||--o{ FactOrders : customer_id
  DimCustomer ||--o{ Cohorts : customer_id
  DimCategory ||--o{ FactOrders : category_id
  DimChannel ||--o{ FactOrders : channel_id
  DimChannel ||--o{ FactMarketing : channel_id
  DimSegment ||--o{ FactOrders : segment_key
  FactOrders ||--o{ FactItems : order_id
  DimProduct ||--o{ FactItems : product_id
```

`FactOrders` contains 30,000 unique orders. `FactItems` contains 60,209 product lines. `FactMarketing` contains 3,190 day/channel observations. Cohorts use customer-level first-purchase eligibility. This diagram omits Desktop-generated local date relationships and disconnected controls; inspect [the actual relationship definitions](../powerbi/DecisionStudio.SemanticModel/definition/relationships.tmdl) for the complete source.

The 18 business/control tables are `FactOrders`, `FactItems`, `FactMarketing`, `DimDate`, `DimCustomer`, `DimCategory`, `DimChannel`, `DimSegment`, `DimProduct`, `Cohorts`, `DataTrust`, `Recovery`, `InterventionCost`, `MinimumSample`, `Metric`, `SensitivityRecovery`, `BaselineMonth` and `ComparisonMonth`.

## Grain and aggregation decisions

- **Order economics:** order totals reconcile to line gross, discount and COGS. Each order has one category in this synthetic snapshot. Shared order costs and refunds are not allocated to individual products.
- **Product economics:** product filtering reaches `FactItems`. Product merchandise margin is before refunds, logistics, fees and marketing; it is not product contribution or net profit.
- **Marketing:** shared date/channel dimensions preserve spend on days with no orders. Unsupported category, region, customer, product and discount attribution returns blank rather than allocating spend arbitrarily.
- **Segments:** 30 mutually exclusive category-region segments prevent double-counting exposure. `DecisionSegments.csv` is a fixed audit summary; report measures recalculate ranking and minimum-sample eligibility in the current filter context.
- **Customer cohorts:** first delivered-outcome purchase determines the cohort. Only complete 90-day cohort months are included. An order-month filter does not redefine acquisition cohort membership. Totals use customer counts.
- **Money and unknowns:** monetary values use integer paise until presentation. Unknown regions are retained. Exposure sums only negative-order contribution and is not an estimate of recoverable savings.

## Controls and report interactions

`Recovery`, `InterventionCost`, `MinimumSample` and `Metric` are disconnected selector tables. `SensitivityRecovery` is a separate axis, so choosing a recovery assumption does not remove the rest of the 0–40% sensitivity curve. `BaselineMonth` and `ComparisonMonth` independently select the months compared by the current release.

The scenario models relative avoidance of observed mature-return cost at fixed demand; intervention cost applies to every selected mature order. Observational delivery/return differences do not establish intervention effects. Drillthrough uses `segment_key` to connect diagnostic segments to order evidence.

## Refresh and verification boundary

Run `python scripts/reproduce.py` to rebuild and check the data and SQL without rewriting native report definitions. Run `python scripts/configure_data_path.py`, open the PBIP, then refresh in Desktop to relocate the CSV source. SQL uses the separate `decision_studio` database; a rebuild fails if it already exists.

Recorded evidence covers 14 regression tests, core native checks, 519 additional commerce DAX comparisons, 302 commerce MySQL comparisons and 40 period comparisons. GitHub Actions rebuilds data and checks saved native results; it does not launch Desktop or host a Power BI Service report. See [QA](quality-assurance.md), [current release](premium-dashboard-release.md) and [data dictionary](data-dictionary.md).
