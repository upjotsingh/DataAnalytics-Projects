# Global Mobile Market Analysis & Revenue Forecasting (Tableau)

A project analysing 39,960 mobile sales records across 10 brands,
10 countries and 50 products between January 2022 and June 2024,
representing $3.53 billion in revenue. Completed as a group project
in the Master of Data Analytics program at the University of Niagara
Falls Canada.

**Interactive Dashboard:** [View on Tableau Public][live]

**Workbook:** [Global_Mobile_Market_Analysis.twbx](Global_Mobile_Market_Analysis.twbx)

[![Market Performance Dashboard](images/market_performance.png)][live]

## What the project does

- **Data modelling:** connects four tables (Sales, Products, Countries
  and Dates) using many-to-one relationships in Tableau
- **Cleaning:** handles missing country codes, sales channels and
  customer ratings while preserving overall revenue
- **Exploration:** analyses quarterly revenue growth, brand performance,
  geographical distribution, customer ratings and 5G adoption
- **Forecasting:** compares exponential smoothing models with and
  without seasonality to predict revenue over the next four quarters
- **Prescriptive analytics:** develops a weighted Opportunity Score
  to classify brands into Invest, Maintain, Fix and Review categories
- **Sensitivity analysis:** uses adjustable parameters to evaluate
  how different business priorities affect brand rankings

## Data Model

![Data Model](images/data_model.png)

## Results

| Metric | Value |
|--------|------:|
| Total Sales Records | 39,960 |
| Total Revenue | $3.53B |
| Brands | 10 |
| Countries | 10 |
| Products with Sales | 50 |
| Q1 2022 Revenue | $201.5M |
| Q2 2024 Revenue | $458.0M |
| Forecasted Q2 2025 Revenue | $557.4M |

## Revenue Forecasting

![Revenue Forecast](images/revenue_forecast.png)

A trend-based exponential smoothing model without seasonality
was selected due to the limited historical observations and
potential influence of new product launches.

| Quarter | Forecasted Revenue |
|---------|-------------------:|
| Q3 2024 | $485.9M |
| Q4 2024 | $509.8M |
| Q1 2025 | $533.6M |
| Q2 2025 | $557.4M |

## Brand Opportunity Score

[![Brand Decision Tool](images/brand_decision_tool.png)][live]

A weighted scoring model was developed using four normalised
business metrics to evaluate investment opportunities.

| Metric | Weight |
|--------|-------:|
| Revenue Growth | 40% |
| Total Revenue | 30% |
| Customer Rating | 20% |
| 5G Revenue Share | 10% |

### Top Investment Opportunities

| Brand | Revenue | Growth | Opportunity Score |
|-------|--------:|-------:|------------------:|
| Google | $548.9M | +76.1% | 0.856 |
| Huawei | $613.9M | +8.2% | 0.588 |
| Vivo | $171.3M | +91.6% | 0.552 |

Google remained in the Invest category across all tested weighting
scenarios. Vivo recorded the highest revenue growth but moved to
Maintain when all four metrics received equal weight.

## Key Findings

- Quarterly revenue increased from $201.5M to $458.0M over the
  analysis period.
- Huawei generated the highest total revenue of $613.9M.
- Vivo and Google recorded the strongest revenue growth in
  H1 2024 compared with H1 2023.
- The top 10 mobile models accounted for 48.9% of total revenue.
- Google demonstrated the most consistent investment priority
  across different scoring scenarios.

## Limitations

- Revenue forecasting is based on 10 quarters of historical data.
- Seven upcoming product launches were excluded from the forecast.
- Opportunity Score weights reflect business assumptions.
- Brand scores are relative to the 10 brands included in the dataset.
- Customer ratings are based on 39,130 rated sales records.

## My Contribution

Developed the revenue forecasting models, designed the weighted
Opportunity Score, performed sensitivity analysis and formulated
prescriptive recommendations for brand investment decisions.

## How to Explore

Open the [interactive dashboard on Tableau Public][live] or download
the `.twbx` workbook and open it in Tableau Desktop. The Excel
dataset is included in the packaged workbook.

Explore the Market Performance and Brand Decision Tool dashboards.
Adjust the scoring weights and classification thresholds to evaluate
alternative investment strategies.

## Tools

Tableau Desktop, Microsoft Excel, Calculated Fields, Parameters,
Exponential Smoothing, Sensitivity Analysis and Tableau Stories

[live]: https://public.tableau.com/views/Global_Mobile_Market_Analysis/MarketPerformance?:language=en-US&:sid=&:redirect=auth&:display_count=n&:origin=viz_share_link