# Canadian Retail Sales & Profitability Analysis (Tableau)

A project analyzing 1,000 retail orders from 441 customers across 10 Canadian
provinces between 2022 and 2024 to identify revenue trends, profitability
patterns and the impact of discount strategies. Completed as a group project
in the Master of Data Analytics program at the University of Niagara Falls Canada.

**Interactive Dashboard:** [View on Tableau Public](https://public.tableau.com/app/profile/upjot.singh/viz/CanadianRetailSalesProfitabilityAnalysis/CanadianRetailSalesProfitabilityAnalysis)

**Workbook:** [Canadian Retail Sales & Profitability Analysis.twbx](Canadian%20Retail%20Sales%20%26%20Profitability%20Analysis.twbx)

[![Tableau Dashboard](images/TableauDashboard.png)](https://public.tableau.com/app/profile/upjot.singh/viz/CanadianRetailSalesProfitabilityAnalysis/CanadianRetailSalesProfitabilityAnalysis)

## What the project does

- **Cleaning:** handles missing discounts, sales channels and customer
  demographics, checks for duplicate transactions and validates reference keys
- **Data preparation:** integrates four datasets (Sales, Customers, Products
  and Regions) using three left joins in Tableau Prep Builder
- **Exploration:** analyzes monthly revenue, profitability, product performance,
  customer segments, regional sales and discount patterns
- **Visualization:** uses KPI cards, line charts, Sankey diagrams, scatter
  plots, geographical maps, treemaps and heatmaps
- **Forecasting:** explores future revenue and profit trends using historical
  monthly sales data
- **What-if analysis:** uses a dynamic discount cap parameter (0–20%) to
  simulate changes in profitability

## Results

| Metric | Value |
|--------|------:|
| Total Orders | 1,000 |
| Net Revenue | $363,830 |
| Total Product Cost | $246,388 |
| Gross Profit | $117,442 |
| Profit Margin | 32.3% |
| Simulated Profit with 10% Discount Cap | $123,233 |
| Potential Profit Improvement | **$5,791 (+4.9%)** |

All monetary values are in CAD.

![Sales and Profitability Summary](images/dashboard.png)

## Key findings

- Net revenue declined by **6.6%** between 2022 and 2024 despite an
  increase in orders from 330 to 338.
- Profit margins declined from **37.2% to 20.1%** between orders with
  no discount and those receiving a 20% discount.
- Online sales recorded the lowest profit margin (30.2%), with 82% of
  orders receiving discounts.
- West Coast revenue increased by 64%, while the Prairies experienced
  a 27% decline.
- Limiting discounts to 10% could improve gross profit by approximately
  4.9%, assuming unchanged sales volume.

![Discount vs Profit Margin](images/discount_vs_margin.png)

## Data preparation

The four source tables were cleaned and combined into a single dataset
containing 23 fields using Tableau Prep Builder.

![Tableau Prep Workflow](images/prep_flow.png)

## Limitations

- Forecasting is based on 36 months of historical observations.
- Missing discount values were treated as zero.
- Profit calculations exclude shipping, marketing, returns and overhead.
- What-if analysis assumes unchanged customer purchasing behaviour.
- Some provinces have small sample sizes.

## How to explore

Open the [interactive dashboard on Tableau Public](https://public.tableau.com/app/profile/upjot.singh/viz/CanadianRetailSalesProfitabilityAnalysis/CanadianRetailSalesProfitabilityAnalysis)
or download the `.twbx` workbook and open it in Tableau Desktop.

Use the date, category, sales channel, province and profit margin filters
to explore different segments. Adjust the Max Discount Cap parameter to
simulate alternative discount strategies.

## Tools

Tableau Desktop, Tableau Prep Builder, Calculated Fields, Parameters,
Forecasting, Trend Analysis and Tableau Stories