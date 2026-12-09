# Sakila Rental Analytics (MySQL)

Advanced SQL queries on the Sakila sample database (a DVD rental store):
window functions, subqueries, CTEs, multi-table joins, data modification,
and a reusable analytical table. Completed as a group assignment in the
Master of Data Analytics program at the University of Niagara Falls Canada.

## Queries
File: [`sakila_rental_analysis_queries.sql`](sakila_rental_analysis_queries.sql)

| # | Task | Techniques |
|---|------|------------|
| 1 | Total rentals per film, split into quartiles | CTE, `NTILE(4)`, joins |
| 2 | Films priced above their category average | Derived-table subquery, joins |
| 3 | Rank films by replacement cost within each language | `DENSE_RANK()`, `PARTITION BY` |
| 4 | Days between a customer's consecutive rentals | `LEAD()`, `DATEDIFF()`, `IFNULL()` |
| 5 | Top 10 categories by total rentals | 4-table join, `GROUP BY`, `LIMIT` |
| 6 | Insert, update and delete a category, each verified | `INSERT`, `UPDATE`, `DELETE`, `LAST_INSERT_ID()` |
| 7 | Build and populate an analytical table | `CREATE TABLE`, `INSERT ... SELECT`, CTE, window `AVG`, `NTILE` |

Every query has comments explaining its logic, the tables used, and why
it meets the requirement.

[View query outputs (PDF)](outputs/Sakila_Query_Outputs.pdf)

## How to run
1. In MySQL Workbench, run `databases/sakila-schema.sql` (creates the `sakila` schema and tables).
2. Run `databases/sakila-data.sql` (loads the data).
3. Run `sakila_rental_analysis_queries.sql`.

Note: the schema script drops and recreates any existing `sakila` schema.
Part 6 and 7 modify the database (a category is inserted and deleted
again, and the `film_rental_analysis` table is created).

## Database credit
The Sakila sample database (`databases/` folder) is provided by Oracle under
a BSD-style license. The copyright notice is kept at the top of each file.

## Tools
MySQL, MySQL Workbench
