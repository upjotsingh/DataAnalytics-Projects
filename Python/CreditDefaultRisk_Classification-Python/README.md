# Predicting Credit Default Risk (scikit-learn)

A project that predicts whether a loan ends in default (charged off)
using 85,000 loan applications and 45,000 credit inquiries. Completed in the
Master of Data Analytics program at the University of Niagara Falls Canada.

Notebook: [`credit_default_risk_analysis.ipynb`](credit_default_risk_analysis.ipynb)
(all charts and results are saved inside it, so GitHub shows them without
running anything)

## What the notebook does
- **Cleaning:** parses numbers stored as text (repayment term, origination
  date, employment tenure, debt-to-income ratio), fills missing values (median
  for numeric columns, "unknown" for employment tenure) and builds regional
  features from the inquiries file (average screening score, median
  debt-to-income, inquiry count), merged on region code
- **Target:** `Charged Off` = 1, `Fully Paid` = 0. The classes are balanced,
  42,500 loans each
- **Exploration:** 7 charts covering default rates by housing status, income
  verification, loan purpose and region, an income boxplot and a correlation
  heatmap. Small business and moving loans had the highest default rates
  (above 60%), and renters defaulted more often than owners (about 55%)
- **Modelling:** 8 features (annual income, debt-to-income, revolving
  utilisation, repayment term, loan purpose, housing status, income
  verification status, risk grade band), label-encoded and standardised,
  with a stratified 80/20 split (68,000 train, 17,000 test) and
  `random_state=42`

## Results

| Model | Accuracy | Precision | Recall | F1 | ROC-AUC |
|-------|----------|-----------|--------|----|---------|
| Logistic Regression | 0.657 | 0.665 | 0.633 | 0.649 | **0.714** |
| Random Forest | 0.627 | 0.626 | 0.631 | 0.629 | 0.677 |

Logistic Regression performed best on every metric except recall, where the
two are nearly tied. Both models beat random guessing (50%), but the gains are
modest. The ROC curves and the Random Forest confusion matrix are in the
notebook.

## Limitations
- No hyperparameter tuning
- Random train/test split rather than a time-based one
- The data is balanced 50/50, which is far from real default rates, so
  results would not transfer directly to a real portfolio
- Nominal categories are label-encoded
- Outliers (income up to $8.9M, debt-to-income up to 999) were kept

## Data
The two CSVs are in `datasets/`.

## How to run
Install the requirements with
`pip install pandas numpy matplotlib seaborn scikit-learn jupyter`, then open
the notebook from this folder and run all cells.

## Tools
Python, pandas, scikit-learn, seaborn, matplotlib, Jupyter Notebook