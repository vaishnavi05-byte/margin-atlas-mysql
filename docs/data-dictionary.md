# Dataset inventory and data dictionary

## Approximate data volume

**Approximately 30K orders and 60K item lines; exact committed snapshot below.** All eight source tables contain **102,107 rows combined**, occupying approximately **7.29 MB of uncompressed CSV** (decimal MB, excluding derived copies, reports and screenshots). These are different grains, so the combined row count is not a transaction count.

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

Counts exclude CSV headers. Sizes measure the committed source files, not a database or compressed PBIX. Derived exports repeat source observations and must not be added to source counts as new transactions.

## Source fields and contracts

| Table / field | Meaning and analytical use |
|---|---|
| `fact_orders.order_id` | Unique economic grain; links every order to its product lines |
| `customer_id`, `category_id`, `channel_id` | References to customer, category and acquisition-channel dimensions |
| `order_date`, `promised_date`, `delivered_date` | Placement, promise and observed delivery dates; outcomes observed by the snapshot |
| `status`, `payment_method` | Delivered / Cancelled / In transit and payment method; preserve status intersections in measures |
| `gross_paise`, `discount_paise`, `refund_paise` | Gross merchandise amount, discount and observed refund, in integer paise |
| `cogs_paise`, `recovered_inventory_paise` | Product cost and inventory value recovered from returns |
| `fulfilment_paise`, `payment_fee_paise`, `reverse_logistics_paise` | Shared order-level variable costs |
| `net_sales_paise` | Gross minus discount minus refund |
| `net_product_cost_paise` | COGS minus recovered inventory |
| `contribution_before_marketing_paise` | Net sales minus net product cost, fulfilment, payment fees and reverse logistics |
| `return_flag`, `late_flag`, `delivery_eligible`, `return_mature`, `new_customer` | Binary outcome and eligibility flags; date logic is checked before analysis |
| `fact_order_items.quantity` | Units on a line; line count and unit count are different |
| `fact_order_items.gross_paise`, `discount_paise`, `cogs_paise` | Reconcile to the corresponding order totals |
| `fact_marketing.spend_paise` | Spend at day × acquisition-channel grain; no product/customer attribution |
| `dim_customer.region`, `city_tier`, `acquisition_channel_id`, `first_order_date` | Synthetic profile and acquisition attributes; missing regions are handled explicitly |
| `dim_product.category_id`, `product`, `list_price_paise`, `unit_cost_paise` | Product category, label and synthetic price/cost attributes |
| `dim_date.date`, `month`, `year`, `month_number` | Complete daily calendar supporting consistent date aggregation |

## Metric interpretation

**Net sales** subtract refunds from merchandise sales. **Contribution** excludes fixed overhead and taxes, so it is not net profit. **Negative-order exposure** is the absolute contribution of negative orders only; profitable orders do not offset it. **Mature return rate** uses delivered orders observed for at least 30 days at the snapshot. **90-day repeat purchase** requires both placement and delivery of another order before the first-purchase date plus 90 days; only fully observed first-purchase months qualify.

The source represents a fictional Indian D2C retailer in INR, with no partial returns, mixed-category orders, multi-currency accounting or estimated causal uplift. Hypothetical scenario gains are not realized savings.

## Derived decision exports

| File | Rows | Grain / key |
|---|---:|---|
| `FactOrders.csv` | 30,000 | One enriched order; `order_id` |
| `FactItems.csv` | 60,209 | One enriched product line; `line_id` |
| `FactMarketing.csv` | 3,190 | One day × channel |
| `Cohorts.csv` | 6,809 | One customer in a fully observed first-purchase cohort |
| `DimSegment.csv` | 30 | One exclusive category-region segment |
| `DecisionSegments.csv` | 30 | One fixed full-snapshot segment summary |
| `SegmentMonths.csv` | 580 | One observed month × segment summary |
| `DataTrust.csv` | 8 | One source-table audit summary |

`DimCustomer`, `DimProduct`, `DimCategory`, `DimChannel` and `DimDate` are also exported for the model. The 6,809 cohort customers belong to eligible January 2025–June 2026 first-purchase months, rather than all 8,000 source profiles. Segment summaries are audit outputs, not extra orders.

Additional enriched order fields include `segment_key`, `negative_order`, `negative_contribution_paise`, `mature_returns`, `scenario_return_base_paise`, `delivery_days` and exact `discount_band` classifications. Item exports separate recognized delivered units from source quantities. Money remains integer paise until measures divide by 100.

## Evidence and verification

Exact source counts, foreign-key checks and SHA-256 fingerprints are recorded in [data/validation.json](../data/validation.json). The eight source exports contain the same records as the earlier MySQL branch. LF/CRLF line endings may differ, so raw byte counts and file hashes can differ across checkouts. Native definitions are in [the semantic model](../powerbi/DecisionStudio.SemanticModel/definition/tables); metric formulas are in [measures.dax](../powerbi/measures.dax). Read [architecture](architecture.md) and [QA](quality-assurance.md) for relationships and execution evidence.
