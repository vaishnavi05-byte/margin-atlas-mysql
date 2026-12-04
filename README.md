# Margin Atlas

**SQL / MySQL · Python · Power BI / DAX**

**Review the SQL:** [Query guide, business questions and execution order](sql/README.md) · [Current-suite interview walkthrough](https://github.com/vaishnavi05-byte/margin-atlas-mysql/blob/codex/decision-studio/docs/interview-walkthrough.md)

## Current twelve-page dashboard suite

The current flagship is **[Margin Atlas Decision Studio](https://github.com/vaishnavi05-byte/margin-atlas-mysql/tree/codex/decision-studio)**: 12 native Power BI analytical pages, 73 DAX measures, SQL/Python reconciliation and automated checks. It uses an explicitly synthetic snapshot of 30,000 orders, 60,209 line items and 60 products.

The redesigned midnight-blue, turquoise and coral workspace adds independent period comparisons to the existing channel, promotions, payment, products, delivery, cohorts, investigation and scenario pages. Navigation, native filters and order evidence connect each view.

[Open the final project and gallery](https://github.com/vaishnavi05-byte/margin-atlas-mysql/tree/codex/decision-studio) | [Download the current PBIX](https://github.com/vaishnavi05-byte/margin-atlas-mysql/raw/refs/heads/codex/decision-studio/powerbi/MarginAtlasDecisionStudio_Premium.pbix) | [Design and interaction guide](https://github.com/vaishnavi05-byte/margin-atlas-mysql/blob/codex/decision-studio/docs/premium-dashboard-release.md)

Product merchandise margin is before refunds and shared costs; scenarios are hypothetical, not achieved savings. The earlier MySQL implementation is preserved below.

## SQL analysis implementation

The project includes an independently executable SQL analysis layer, with source-to-mart contracts and a MySQL integration workflow. **All Python remains present and counted.** [SQL implementation, execution steps and evidence](docs/sql-first-analysis.md).

## Project guide

[Current twelve-page suite](https://github.com/vaishnavi05-byte/margin-atlas-mysql/tree/codex/decision-studio) · [Data volume](#approximate-data-volume) · [Data architecture](#data-architecture) · [Repository structure](#repository-structure) · [Data dictionary](docs/data-dictionary.md)

## Approximate data volume

**Approximately 30K orders and 60K item lines; exact committed snapshot below.** All eight source tables contain **102,107 rows combined**, occupying approximately **7.19 MB of uncompressed CSV** (decimal MB, excluding derived copies, reports and screenshots). These are different grains, so the combined row count is not a transaction count.

| File | Rows | Grain / key |
|---|---:|---|
| `fact_orders.csv` | 30,000 | One order; `order_id` |
| `fact_order_items.csv` | 60,209 | One product line; `line_id`, linked by `order_id` / `product_id` |
| `dim_customer.csv` | 8,000 | One synthetic customer profile; `customer_id` |
| `dim_product.csv` | 60 | One product; `product_id` |
| `dim_category.csv` | 5 | One category; `category_id` |
| `dim_channel.csv` | 5 | One acquisition channel; `channel_id` |
| `dim_date.csv` | 638 | One calendar day; `date` |
| `fact_marketing.csv` | 3,190 | One day × channel; (`date`, `channel_id`) |

Order dates run from **1 January 2025 to 30 September 2026**, with a fixed observation snapshot of **30 September 2026**. The data is synthetic. Customer profiles are not necessarily purchasing customers; line rows are not units. Marketing contains **638 days × 5 channels = 3,190 rows**.

[Full field dictionary and metric contracts](docs/data-dictionary.md). The same eight source exports underpin both the original MySQL report and the current Decision Studio suite.

## Data architecture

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

[Detailed database relationships, transformation stages and validation](docs/architecture.md)

## Earlier MySQL implementation

An e-commerce analytics project investigating how discounts,

returns, fulfilment costs, and marketing affect contribution.

## Report previews

[View the four-page PDF](docs/Margin%20Atlas.pdf) |

[Download the Power BI report](Margin%20Atlas.pbix)

### Executive Overview

![Executive Overview](docs/images/overview.png)

### Promotions & Returns

Paid Social case study.

![Promotions and Returns](docs/images/promotions-returns.png)

### Delivery Performance

East-region case study.

![Delivery Performance](docs/images/delivery-performance.png)

### Customer Cohorts

All eligible cohorts and regions.

![Customer Cohorts](docs/images/customer-cohorts.png)

## Tools

MySQL, Python, Power BI, and GitHub.

## Data

Synthetic demonstration data generated with Python.

## Data pipeline and validation

- Created and populated all eight MySQL tables.

- Generated, validated, and loaded 60 products and 8,000 customers.

- Logged 20 duplicate customer rows and repaired 30 missing regions.

- Loaded 30,000 orders and 60,209 product lines.

- Reconciled each order's gross amount, discount, and product cost.

- Updated customer first-purchase dates from delivered orders.

- Loaded 3,190 daily marketing records across five channels.

- Verified zero reconciliation issues in the final database checks.

## Simulation notes

- All data, budgets, costs, and business scenarios are synthetic.

- The reporting snapshot is 30 September 2026.

- Higher Paid Social promotions and East-region delivery delays

  were deliberately introduced for analytical practice.

 ## Power BI report

- Built an interactive Overview page in Margin Atlas.pbix.

- Added six KPI cards, a monthly trend, and a channel comparison.

- Added date-range and acquisition-channel slicers.

- Validated date and channel filters against source-data totals.

- Marketing spend is analyzed at date and acquisition-channel level.

## Promotions & Returns

- Added four KPIs, monthly discount and return trends, and a before/after comparison.

- Included only delivered orders with at least 30 days of follow-up.

- Validated Paid Social results against SQL: return rate rose from 10.78% to 16.89%, while contribution before marketing per mature order fell from INR 2,281.84 to INR 1,166.13.

- Documented the fixed snapshot, partial latest cohort, and limitations of causal interpretation.

## Delivery Performance

- Added date and region filters, four mature-order KPIs, a monthly trend, and a before/after comparison.

- Validated East-region results against SQL: late delivery rate rose from 9.86% to 24.29%, and return rate rose from 11.56% to 13.14%.

- Contribution before marketing per mature order fell from INR 2,186.42 to INR 1,998.35.

- Documented the observation window and limitations of causal interpretation.

## Customer Cohorts

- Analyzed 18 first-purchase cohorts from January 2025 through June 2026, requiring a complete 90-day observation window for each cohort.

- Counted customers with another order placed and delivered within 90 days of their first delivered purchase.

- Validated 6,809 eligible customers and 3,410 repeat customers: an overall repeat purchase rate of 50.08%, calculated from customer counts.

- Verified the June 2026 filter: 416 customers, 204 repeat customers, and a 49.04% repeat rate.

## Using the report

- Open the PDF or preview images for a static overview.

- Open `Margin Atlas.pbix` in Power BI Desktop for interactive filtering. The imported data is already included in the report.

- Before refreshing on another computer, update the eight CSV queries' local source paths to that computer's `data/powerbi` folder.

- The saved Promotions & Returns page highlights Paid Social; Delivery Performance highlights East. Clear those slicers to explore other groups.

- Customer Cohorts uses first-purchase month and region filters. Its page filter includes only eligible 90-day cohorts.

## Metric definitions

| Metric | Definition |

|---|---|

| Net sales | Gross sales minus discounts and refunds |

| Net product cost | Product cost minus recovered inventory value |

| Contribution before marketing | Net sales minus net product cost, fulfilment, payment fees, and reverse logistics |

| Contribution after marketing | Contribution before marketing minus marketing spend |

| Contribution margin | Contribution after marketing divided by net sales |

| Mature delivered orders | Delivered orders with at least 30 days of follow-up by the snapshot |

| Mature discount rate | Total discounts divided by total gross sales within mature delivered orders |

| Mature return rate | Returned mature orders divided by mature delivered orders |

| Contribution per mature order | Contribution before marketing within mature delivered orders divided by their count |

| 90-day repeat purchase rate | Eligible customers with a qualifying repeat order divided by all eligible customers |

A qualifying repeat order must be another delivered order, placed on or after the first-purchase date and both placed and delivered before that date plus 90 days. An entire first-purchase month must have a complete observation window.

## Scope and limitations

- All data and business scenarios are synthetic. Before/after differences are descriptive and do not establish causal effects or realized business improvements.

- The fixed reporting snapshot is 30 September 2026.

- Financial trends group orders by placement date. Refunds are assigned to their original orders using outcomes observed by the snapshot.

- Contribution excludes overhead, taxes, and other unmodeled costs.

- Marketing spend exists only at date and acquisition-channel level. Marketing-dependent measures return blank under unsupported category, product, or customer filters.

- Acquisition channel represents the customer's original source, including repeat orders.

- Each order contains one category. Product-level refunds and shared costs have not been allocated.

- Recent order cohorts have incomplete return observation. The mature-order pages include a partial August 2026 cohort.

- Cohort totals use combined customer counts. Eligible first-purchase months run from January 2025 through June 2026.

## Reproducing the project

### Environment

The project was developed with Python 3.15.2, local MySQL, MySQL Workbench, and Power BI Desktop on Windows. Python dependencies are pinned in `requirements.txt`.

Run terminal commands from the repository root:

```powershell

python -m venv .venv

.\.venv\Scripts\python.exe -m pip install -r requirements.txt

```

### Database access

Python connects to `127.0.0.1:3306`, database `margin_atlas`, using the local account `margin_atlas_app`.

Create that account with SELECT, INSERT, UPDATE, and DELETE privileges on the project database. Run schema changes and view creation through a MySQL administrator account.

Scripts prompt for the application account's password using `getpass`.

### Fresh database build order

Use this sequence for a fresh project database. Loaders require empty target tables.

| Step | Files to run in numeric order |

|---|---|

| 1 | SQL files `01_` through `11_`: database, dimensions, facts, and schema additions |

| 2 | Python `01_test_mysql_connection.py`: verify application access |

| 3 | Python files `02_` through `08_`: products and customers; then SQL `12_` and `13_` for verification |

| 4 | Python files `09_` through `20_`: orders, items, financials, validation, and marketing |

| 5 | SQL files `14_` through `17_`: customer first-purchase dates, database checks, and economics views |

| 6 | Python `21_export_powerbi_data.py`: export the eight Power BI CSV files |

| 7 | SQL files `18_` through `21_`: channel, promotion, delivery, and repeat-purchase analyses |

Run each Python file individually. For example:

```powershell

.\.venv\Scripts\python.exe python\01_test_mysql_connection.py

```

The Power BI export reads all eight datasets from one consistent MySQL snapshot and checks expected row counts before writing files. Its `fact_orders.csv` includes derived financial columns from `vw_order_economics`.

To refresh the report, update its CSV source paths to the local `data/powerbi` folder and refresh in Power BI Desktop.

## Repository structure

```text
margin-atlas-mysql/                   # branch: main, earlier MySQL implementation
├── README.md
├── requirements.txt
├── Margin Atlas.pbix                # original interactive 4-page report
├── python/                          # 21 numbered build scripts
│   ├── 01_test_mysql_connection.py
│   ├── 02_generate_products.py
│   ├── 06_clean_customers.py
│   ├── 11_generate_order_items.py
│   ├── 15_validate_orders.py
│   ├── 17_load_orders_and_items.py
│   └── 21_export_powerbi_data.py
├── sql/                             # 21 numbered MySQL scripts
│   ├── 01_create_database.sql
│   ├── 07_create_fact_orders.sql
│   ├── 10_create_fact_order_items.sql
│   ├── 11_create_fact_marketing.sql
│   ├── 15_verify_database.sql
│   ├── 16_create_order_economics_view.sql
│   ├── 17_create_daily_channel_economics_view.sql
│   ├── 21_analyze_90_day_repeat_purchase.sql
│   ├── analytics/                    # executable SQL marts and contracts
│   └── tests/load_snapshot.sql       # isolated MySQL fixture loader
├── data/
│   ├── raw/                         # generated products, customers, orders and media
│   ├── processed/                   # cleaned / prepared loader inputs
│   ├── audit/                       # duplicates, region repairs and validation logs
│   └── powerbi/                     # 8 reconciled reporting exports
│       ├── fact_orders.csv
│       ├── fact_order_items.csv
│       ├── fact_marketing.csv
│       └── dim_*.csv                # date, customer, product, category, channel
├── docs/
│   ├── architecture.md
│   ├── data-dictionary.md
│   ├── Margin Atlas.pdf
│   └── images/                      # original four dashboard previews
└── .github/workflows/decision-studio.yml
```

Selected files are shown; execute the full numbered sequence in the build-order table above. The twelve-page source, notebooks, regression tests and premium PBIX live on [`codex/decision-studio`](https://github.com/vaishnavi05-byte/margin-atlas-mysql/tree/codex/decision-studio), whose [repository map](https://github.com/vaishnavi05-byte/margin-atlas-mysql/tree/codex/decision-studio#repository-structure) documents that release.
