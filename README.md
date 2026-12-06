# Margin Atlas Decision Studio

**[Open the interactive dashboard](https://margin-atlas-mysql.vercel.app/)** · Public browser demo · No sign-in required

[Profitability bridge, leakage and scenario evidence](docs/decision-views.md)

**SQL / MySQL · Python · Power BI / DAX**

Investigate retail contribution leakage, inspect the orders behind it, and test the economics of a proposed intervention. This project combines an audited **synthetic** retail dataset with an interactive **12-page Power BI report**, an executable MySQL analysis layer and independent Python reconciliation.

[Download Power BI report](https://github.com/vaishnavi05-byte/margin-atlas-mysql/raw/refs/heads/portfolio/powerbi/MarginAtlasDecisionStudio_Premium.pbix) · [Explore the SQL](sql/README.md) · [Python notebook](notebooks/01_profitability_investigation.ipynb) · [Key findings](#key-findings)

![Business pulse: retail sales and contribution trends with native Power BI filters](docs/images/Business%20pulse.png)

## The business question

Where do orders lose contribution, and which customer, product and fulfilment patterns deserve investigation first?

The report moves from the overall business picture to category-region exposure, then to individual orders and a cost-sensitivity calculation. Its simulated snapshot contains **30,000 orders, 60,209 item lines, 8,000 customer profiles and 60 products**, from January 2025 through September 2026.

## Key findings

| Finding | Evidence | Decision supported |
| --- | --- | --- |
| A small set of segments concentrates negative-order exposure | The top five sample-eligible segments contain **44.97%** of the exposure | Prioritize those segments for cost and return-reason review |
| Positive total contribution can conceal individual losses | **4,159 orders** have negative contribution, totaling **INR 4,699,911.63** in exposure | Inspect order-level cost components rather than sales alone |
| A proposed intervention needs a break-even check | The documented 15% return-cost-avoidance scenario gives a break-even cost of **INR 70.31 per mature order** | Compare a proposed cost with an explicit, fixed-demand scenario |

Net sales are **INR 142,622,893.00** and contribution before marketing is **INR 61,302,497.37**. Negative-order exposure is the absolute contribution of losing orders only. Scenario values are hypothetical, not achieved savings.

[Full findings](docs/findings.json) · [Metric definitions](#metric-definitions) · [Validation evidence](docs/quality-assurance.md)

## What I built

| Layer | Implementation | Review the work |
| --- | --- | --- |
| SQL | Relational schema, analytical views, CTEs, window ranking, complete cohorts and source-to-mart contracts | [Query guide](sql/README.md), [analysis layer](docs/sql-first-analysis.md) |
| Python | Source auditing, accounting reconciliation, cohort preparation and independent pandas investigations | [Preparation](scripts/reproduce.py), [commerce notebook](notebooks/02_commerce_dashboards.ipynb) |
| Power BI | 73 DAX measures, native filters, period comparisons, order drillthrough and scenario controls | [PBIX](powerbi/MarginAtlasDecisionStudio_Premium.pbix), [editable PBIP](powerbi/DecisionStudio.pbip) |
| Verification | Python regression tests, executed MySQL checks, and recorded native DAX reconciliation | [QA guide](docs/quality-assurance.md), [SQL evidence](docs/sql-first-validation.json) |

```mermaid
flowchart LR
    A[Audited source CSVs] --> B[MySQL analysis]
    A --> C[Python reconciliation]
    B --> D[Reporting exports]
    C --> D
    D --> E[Power BI report]
```

Orders, item lines and marketing spend keep their own grains. The report imports the committed CSV snapshot; the MySQL and Python analyses independently verify its measures. [Architecture and data model](docs/architecture.md).

## Explore the report

| View | What to investigate |
| --- | --- |
| Business pulse | Sales and contribution over time, by channel and category |
| Leakage explorer and Decision queue | Category-region exposure, evidence and sample-eligible priorities |
| Delivery signals and Customer cohorts | Mature return outcomes and complete 90-day customer windows |
| Channel economics and Promotion diagnostics | Channel contribution after media spend and descriptive discount-band differences |
| Payment and fulfilment | Payment fees, shipping costs and observed order outcomes |
| Product and baskets | Product sales, recognized units and merchandise margin before shared costs |
| Compare periods | Independently selected baseline and comparison periods |
| Scenario lab and Order evidence | Intervention assumptions, sensitivity and native order drillthrough |

### Compare two periods

![Compare periods: independent month selectors, signed changes and channel or region comparisons](docs/images/Compare%20periods.png)

<details>
<summary>View customer, channel and promotion dashboards</summary>

### Customer cohorts

![Customer cohorts: complete-window repeat-purchase analysis](docs/images/Customer%20cohorts.png)

### Channel economics

![Channel economics: contribution after observed marketing spend](docs/images/Channel%20economics.png)

### Promotion diagnostics

![Promotion diagnostics: contribution and mature return outcomes by discount band](docs/images/Promotion%20diagnostics.png)

</details>

In Power BI Desktop, Ctrl-click navigation buttons. Right-click a segment in the leakage or decision table and choose **Drill through → Order evidence**. Reset clears the current page's slicers. [Dashboard catalog and controls](docs/dashboard-suite.md).

## Reproduce and verify

Open the downloaded PBIX in Power BI Desktop to explore its included snapshot. To rebuild the analysis, clone this repository and run:

```bash
python scripts/reproduce.py
python -m pip install -r requirements.txt
python scripts/analyze_independently.py
```

For the editable report, run `python scripts/configure_data_path.py`, open `powerbi/DecisionStudio.pbip`, and refresh. MySQL execution instructions, schema setup and notebook steps are in the [technical guide](docs/project-guide.md#reproduce) and [SQL guide](sql/README.md).

## Validation

- **14 Python regression tests** cover source and analytical rules.
- **302 MySQL comparisons** reconcile the commerce diagnostics against independent analysis.
- **519 native DAX comparisons** and **40 period-comparison checks** verify the expanded report measures.
- GitHub Actions runs the [analytical regression checks](https://github.com/vaishnavi05-byte/margin-atlas-mysql/actions/workflows/check.yml) and [MySQL analytics workflow](https://github.com/vaishnavi05-byte/margin-atlas-mysql/actions/workflows/sql-analytics.yml).

The DAX evidence records actual Desktop engine executions. CI rechecks saved evidence and source bindings; it does not launch Power BI Desktop. [Recorded verification](docs/github-actions-verification.json).

## Metric definitions

**Net sales** subtract discounts and refunds from gross sales. **Contribution** also subtracts COGS after recovered inventory, fulfilment, payment fees and reverse logistics; fixed overhead and taxes are excluded. **Mature return rates** use delivered orders observed for at least 30 days. Marketing remains at date/channel grain, without invented product or customer attribution.

The source is synthetic. Customer activity and intervention scenarios describe the simulated snapshot; they do not establish client results, causal uplift or realized savings. [Data dictionary and eligibility rules](docs/data-dictionary.md).

## Technical documentation

[Complete project guide](docs/project-guide.md) · [Architecture](docs/architecture.md) · [SQL implementation](docs/sql-first-analysis.md) · [Data dictionary](docs/data-dictionary.md) · [Interview walkthrough](docs/interview-walkthrough.md)

Portfolio by [Vaishnavi Bopche](https://github.com/vaishnavi05-byte).

Other projects: [Olist Operations Studio](https://github.com/vaishnavi05-byte/ecommerce-sales-analysis) · [Retail Customer Analytics](https://github.com/vaishnavi05-byte/retail-customer-analytics-sql-python-excel)
