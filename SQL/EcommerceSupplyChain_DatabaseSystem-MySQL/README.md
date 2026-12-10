# E-Commerce & Supply Chain Database (MySQL)

A relational database for an e-commerce and supply chain platform
(`ecommerce_scm`): customers, products, multi-warehouse inventory, orders,
payments, shipments and reviews. Completed as a group project in the
Master of Data Analytics program at the University of Niagara Falls Canada.

![ER Diagram](outputs/er_diagram.png)

## What's inside
File: [`ecommerce_scm_database.sql`](ecommerce_scm_database.sql)

- **13 tables** in third normal form: one-to-many, many-to-many (resolved with the `order_items` and `shipment_items` junction tables), one-to-one (payment per order) and self-referencing (category tree)
- **Semi-structured data:** a JSON column for product specifications and XML manifests for carrier shipments
- **2 views:** `vw_order_summary`, `vw_product_performance`
- **2 stored procedures:** `sp_place_order` (transactional order placement), `sp_update_shipment_status` (validated status changes)
- **4 triggers:** automatic order totals (insert, update, delete) and low-stock reorder alerts
- **Indexes** for common query patterns, including FULLTEXT indexes for search
- **Sample data** (200+ synthetic records), JSON/XML updates and a guarded `DELETE`

## Analytical queries

| # | Analysis | Techniques |
|---|----------|------------|
| 1 | Customer lifetime value and RFM | `LEFT JOIN`, `RANK()` |
| 2 | Product performance with JSON attributes | `JSON_EXTRACT`, `JSON_UNQUOTE`, `NTILE(4)` |
| 3 | Monthly sales time series | `SUM() OVER`, `LAG()`, `DATE_FORMAT` |
| 4 | Carrier performance with XML manifests | `EXTRACTVALUE`, `CASE`, `CAST` |
| 5 | Full-text review search | `MATCH ... AGAINST` |
| 6 | Low-stock alert with reorder recommendation | Subquery, `LEFT JOIN`, `COALESCE` |

Each query is designed to produce a dataset suited to machine learning
(churn and CLV, demand clustering, sales forecasting, carrier logistics,
review sentiment, inventory reorder).

[View outputs (PDF)](outputs/Ecommerce_SCM_Outputs.pdf)

## How to run
1. Open `ecommerce_scm_database.sql` in MySQL Workbench (MySQL 8.0 or later).
2. Run the whole script.

Note: the script drops and recreates the `ecommerce_scm` database. All sample
data is synthetic.

## Tools
MySQL, MySQL Workbench