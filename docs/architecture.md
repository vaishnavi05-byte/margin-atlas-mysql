# MySQL data architecture

This document describes the earlier four-page implementation on `main`. For the current twelve-page report and its TMDL relationships, use [Decision Studio architecture](https://github.com/vaishnavi05-byte/margin-atlas-mysql/blob/codex/decision-studio/docs/architecture.md).

## End-to-end pipeline

```mermaid
flowchart LR
  A["Seeded Python synthetic generators"] --> B["Raw CSVs"]
  B --> C["Cleaning, validation and audit logs"]
  C --> D["MySQL dimensions and fact tables"]
  D --> E["Order and daily-channel economics views"]
  E --> F["8 CSV exports from one consistent snapshot"]
  F --> G["Power Query and four-page Power BI report"]
  F --> H["Current 12-page Decision Studio branch"]
```

This is the implemented `main`-branch pipeline. The current Decision Studio branch extends the same eight exported source tables with independent Python/SQL analysis and native report validation. Both reports import CSV snapshots; a live database connection is not required to explore the included PBIX files.

## Database grains and relationships

The schema contains five dimensions and three facts. Orders have unique `order_id`; lines have unique `line_id` and reference orders/products. Marketing has a unique date/channel grain. Product and order category references use `dim_category`; customer acquisition and order channels use `dim_channel`. The calendar covers 638 days.

```mermaid
erDiagram
  dim_customer ||--o{ fact_orders : customer_id
  dim_category ||--o{ fact_orders : category_id
  dim_category ||--o{ dim_product : category_id
  dim_channel ||--o{ fact_orders : channel_id
  dim_channel ||--o{ dim_customer : acquisition_channel_id
  dim_date ||--o{ fact_orders : order_date
  fact_orders ||--o{ fact_order_items : order_id
  dim_product ||--o{ fact_order_items : product_id
  dim_date ||--o{ fact_marketing : date
  dim_channel ||--o{ fact_marketing : channel_id
```

The diagram describes database relationships, not a claim that every foreign key is an active Power BI relationship. Follow [the numbered SQL schema](../sql) for constraints and [the export script](../python/21_export_powerbi_data.py) for reporting lineage.

## Transformation and quality controls

1. Numbered Python scripts generate synthetic products, customers, order schedules, item lines, financial outcomes and day/channel marketing. Raw files stay in `data/raw/`.
2. Cleaning logs duplicate customers and repairs missing regions. Validation outputs live in `data/audit/`; cleaned loader inputs live in `data/processed/`.
3. MySQL tables retain integer paise and explicit keys. Order gross, discounts and product cost reconcile to item sums. Customer first-purchase dates are updated from delivered orders. Marketing coverage is checked across every calendar day/channel pair.
4. `vw_order_economics` derives net sales, net product cost and contribution. The daily-channel economics view preserves the correct marketing grain instead of allocating spend to products or customers.
5. The export script reads all eight reporting datasets in one read-only, repeatable-read consistent MySQL snapshot. It validates expected row counts before writing any CSVs.
6. Power BI imports the CSVs. The original four pages cover overview, promotions/returns, delivery and customer cohorts. Existing screenshots and report files remain available on `main`.

## Analytical contracts

The snapshot is 30 September 2026. Return rates require 30-day follow-up; repeat-purchase cohorts require complete 90-day windows and use customer-count denominators. Contribution excludes fixed overhead and taxes. Marketing has day/acquisition-channel grain, so unsupported product/customer allocation is not inferred. Each order has one category, and shared order costs are not allocated to products.

The deliberately generated Paid Social promotion and East-region delivery patterns support descriptive practice. Before/after differences and fixed-demand scenarios are not causal estimates or realized improvements. Read [the data dictionary](data-dictionary.md) and README for exact data volumes and metric definitions.
