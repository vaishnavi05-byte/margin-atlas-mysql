# Margin Atlas decisions and evidence

The dataset contains 30,000 synthetic orders. Start with **Profitability & cost bridge** and reconcile INR 142,622,893.00 net sales and INR 61,302,497.37 contribution before marketing. The waterfall starts at gross order value, deducts discounts and refunds, and then subtracts cost of goods, fulfilment, payment and reverse-logistics costs. Recovered inventory offsets cost of goods. The reconciliation uses integer paise and precedes marketing and fixed overhead. The monthly comparison fixes the geography, channel and category while changing the reporting month. Its order-volume and rate terms explain the observed change in the count of negative orders.

Use **Leakage explorer** to review 4,159 negative-contribution orders and INR 4,699,911.63 of loss exposure. At the default 100 mature-order threshold, the five largest eligible category-region segments account for 44.97% of total exposure. Rates use order counts, and Wilson intervals quantify sampling uncertainty for returns among mature orders. Review exposure alongside rate and use the filtered order evidence to investigate which costs recur. The source provides return costs and a maturity flag. Return reasons are unavailable.

In **Scenario lab**, 15% hypothetical avoidance on INR 12,327,777.36 of mature return costs yields INR 1,849,166.60 in gross benefit. Charging INR 10 to each of 26,301 mature orders yields a modeled net benefit of INR 1,586,156.60 and a break-even cost of INR 70.31 per mature order. The scenario fixes the order count and other costs. A pilot with a comparison group would be required to measure actual savings.

## Reproduce

```bash
python -m unittest discover -s tests -v
python scripts/build_web_data.py
node tests/analysis_checks.cjs
python -m http.server 8000 --directory web
```

The browser exporter verifies the order-level identity in [`FactOrders.csv`](../data/powerbi/FactOrders.csv) before publishing the compact month, category, channel and region rollup. The existing order-grain snapshot supplies negative-order and return populations and remains available for drillthrough. The Power BI report remains available through the existing download. See [quality assurance](quality-assurance.md) for native reconciliation. In an interview, explain why negative exposure sums only absolute losses and why the intervention denominator includes all mature orders.

[Desktop preview](images/decision-view-desktop.png) · [Mobile preview](images/decision-view-mobile.png)
