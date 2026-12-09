/*
Part 1: Calculate the total number of rentals for each film in the Sakila database
and partitions these films into quartiles based on their rental counts.

1. How total rentals are calculated?
- Total rental count is calculated by joining film → inventory → rental and counting rental records per film.

2. Window function used for quartile partitioning.
- NTILE(4) is used as a window function to divide all films into four equal quartile groups.

3. ORDER BY logic used to rank films into quartiles. 
- Films are ordered by total rentals in descending order so:
      Quartile 1 = most rented films
      Quartile 4 = least rented films
*/

WITH film_rentals AS (
   SELECT
        f.film_id,
        f.title,
        COUNT(r.rental_id) AS total_rentals
    FROM sakila.film f
    JOIN sakila.inventory i
        ON f.film_id = i.film_id
    JOIN sakila.rental r
        ON i.inventory_id = r.inventory_id
    GROUP BY f.film_id, f.title
)
SELECT
    title,
    total_rentals,
    NTILE(4) OVER (ORDER BY total_rentals DESC) AS rental_quartile
FROM film_rentals
ORDER BY total_rentals DESC;


/*
Part 2: Identify films whose rental rate exceeds the average rental rate for their category.

1. What the inner query computes?
- The inner query groups films by category using film_category and category, then calculates AVG(f.rental_rate) for each category_id. 

2. How the outer query compares each film’s rental rate to that category average? 
- The outer query joins each film to its category average and the WHERE clause compares the film rental rate against the average rental rate of the same category.

3. How the query ensures the comparison is performed per category:
- The comparison is performed per category because the JOIN ON fc.category_id = avg_rate.category_id ensures that
  each film is compared against the average of its OWN category.
*/

SELECT
    c.name AS category_name,
    f.title,
    f.rental_rate,
    ROUND(avg_rates.avg_rental_rate,2)
FROM sakila.film f
JOIN sakila.film_category fc
    ON f.film_id = fc.film_id
JOIN sakila.category c
    ON fc.category_id = c.category_id
JOIN (
        SELECT
            fc_inner.category_id,
            AVG(f_inner.rental_rate) AS avg_rental_rate
        FROM sakila.film f_inner
        JOIN sakila.film_category fc_inner
            ON f_inner.film_id = fc_inner.film_id
        GROUP BY fc_inner.category_id
     ) avg_rates
    ON fc.category_id = avg_rates.category_id
WHERE f.rental_rate > avg_rates.avg_rental_rate
ORDER BY c.name, f.rental_rate DESC;


/*
Part 3: Rank films within each language according to replacement cost.

1. Which ranking window function was used?
- DENSE_RANK() was chosen over RANK() because replacement_cost in Sakila has only a few distinct values (9.99, 14.99, 19.99, 24.99,
    29.99) shared across 1000 films, making ties very common. RANK() would create large gaps in the sequence.
    For example if 50 films share rank 1, the next rank jumps to 51, making the output hard to read and analytically misleading.
    DENSE_RANK() always assigns the next consecutive number after a tie, producing a clean cost tier sequence like 
    1, 2, 3, 4, 5 within each language group.

2. How the PARTITION BY logic works? 
- PARTITION BY l.language_id creates separate ranking groups, ensuring that films are ranked only against other films in the
  same language.

3. How ties are handled? 
- Films sharing the same replacement_cost within the same language receive the same DENSE_RANK value, and the next distinct cost gets
  the immediately following rank number with no gaps skipped. ORDER BY f.replacement_cost DESC assigns higher ranks to films with 
  higher replacement costs
*/

SELECT
    f.title,
    l.name AS language,
    f.replacement_cost,
    DENSE_RANK() OVER (
        PARTITION BY l.language_id
        ORDER BY f.replacement_cost DESC
    ) AS replacement_cost_rank
FROM sakila.film f
JOIN sakila.language l
    ON f.language_id = l.language_id
ORDER BY l.name, replacement_cost_rank;


/*
Part 4: Compute the interval, in days, between consecutive rentals for each customer 

1. How you define “consecutive rentals” for a customer (ordering logic)?
- Consecutive rentals are defined by ordering each customer's rentals chronologically by rental_date. 
  PARTITION BY customer_id scopes the sequence per customer, and ORDER BY rental_date ASC determines which rental comes next.

2. Which window function is used to access the prior or next rental date?
- LEAD() window function is used to access the next rental date within each customer's rental history. 
  It explicitly, notes the default offset of 1, and mentions the NULL behavior on the last row.

3. How the date difference is computed in days?
- DATEDIFF() calculates the difference in days between the current rental date and the next rental date. 
  IFNULL() is used to convert NULL values to 0.
  
 */

SELECT
    rental_id,
    customer_id,
    rental_date,
    IFNULL(
        DATEDIFF(
            LEAD(rental_date) OVER (
                PARTITION BY customer_id
                ORDER BY rental_date
            ),
            rental_date
        ),
        0
    ) AS days_until_next_rental
FROM sakila.rental
ORDER BY customer_id, rental_date;

/*
Part 5: Identify the top 10 film categories ranked by the total number of rentals across all films in each category.

1. How total rentals per category are computed:
- Each rental ties to an inventory item (inventory_id) and each inventory item maps to a film (film_id), 
  and each film belongs to a category via film_category.
  After joining these tables, we got the total rentals grouped at the category level.
 
2. Top 10 Determintation:
- Results are sorted in descending order of rental count. ORDER BY total_rentals DESC sorts categories from most-rented
  to least-rented. LIMIT 10 then retains only the top 10 rows.
 
3. Grouping level:
- Grouping by category name is appropriate to get rentals at the category level. And including c.category_id (the primary key) alongside c.name
  avoids accidental merging of any two categories that might share a name, and satisfies strict SQL GROUP BY requirements.
 */
 
SELECT 
    c.name AS category_name, COUNT(r.rental_id) AS total_rentals
FROM
    sakila.category c
        JOIN
    sakila.film_category fc ON c.category_id = fc.category_id
        JOIN
    sakila.inventory i ON fc.film_id = i.film_id
        JOIN
    sakila.rental r ON i.inventory_id = r.inventory_id
GROUP BY c.category_id , c.name
ORDER BY total_rentals DESC
LIMIT 10;


/*
Part 6: Perform a sequence of operations on the category table. 

------ Part A: INSERT + Verification -------

Purpose:
- Insert a new category record into the category table.

Table Affected:
- sakila.category

Target Condition:
- No condition is required because a new record is being inserted which can be identified by its category name.

Why Verification Works:
- The SELECT query searches for the inserted category name and If the row is returned, the INSERT operation was successful.

*/

INSERT INTO sakila.category (name, last_update)
VALUES ('Romantic', NOW());

/*
Verification for INSERT

Purpose:
- Confirm that the new category record exists.

Table Affected:
- sakila.category

Target Condition:
- WHERE name = 'Romantic'

Why Verification Works:
- It's returning a row and a non-emtpy result which proves that the INSERT statement successfully added the record.

*/

SELECT category_id, name, last_update
FROM sakila.category
WHERE name = 'Romantic';


/*
------- Part B: UPDATE + Verification ------

Purpose:
- Change the category name of the record inserted in Part A.

Table Affected:
- sakila.category

Target Condition:
- WHERE category_id = LAST_INSERT_ID(), because updating a table with name='Romantic' is not safe 
  and should only be done by primary key column.

Why Verification Works:
- Only the newly inserted record matches this condition which prevents changes to existing Sakila records.

*/

UPDATE sakila.category SET name = 'Adventure', last_update = NOW()
WHERE category_id = LAST_INSERT_ID();

/*
Verification for UPDATE

Purpose:
- Confirm that the category name was updated successfully.

Table Affected:
- sakila.category

Target Condition:
- WHERE name = 'Adventure'

Why Verification Works:
- It' returning the row with updated value which confirms the UPDATE operation was applied correctly.

*/

SELECT category_id, name, last_update 
FROM sakila.category
WHERE name = 'Adventure';

/*
--------- Part C: DELETE + Verification --------

Purpose:
- Remove the category record created in Part A and updated in Part B.

Table Affected:
- sakila.category

Target Condition:
- WHERE category_id = LAST_INSERT_ID(), because deleting a table with name='Romantic' is not safe
  and should only be done by primary key column.

Why Verification Works:
- The condition targets only the record created for this question.

*/

DELETE FROM sakila.category WHERE category_id = LAST_INSERT_ID();

/*
Verification for DELETE

Purpose:
- Confirm that the category record has been removed.

Table Affected:
- sakila.category

Target Condition:
- WHERE name = 'Adventure'

Why Verification Works:
- Query returned zero rows, the DELETE operation was successful and the record no longer exists.

*/

SELECT category_id, name FROM sakila.category
WHERE name = 'Adventure';

/*
Part 7: Create an anlytical dataset

--------- PART A ---------

Purpose:
- Create a table that stores analytical metrics for film rentals. But also dropping if already exists.

Tables Used:
- This statement creates a new table only.

How Dataset Supports Analysis:
- The table consolidates film, category, rental,and quartile information for reporting, dashboards, and trend analysis.
  The structure stores pre-computed aggregates (total rentals, average rental rate, quartile) alongside descriptive 
  labels (film title, category name)

Attribute Derivation:
- All columns size are matched to source column types
  alaysis_id          -> primary key included to uniquely identify records and support 
						 future analytical operations | Integer with auto increment
  film_title          -> it will store film title | Varchar of size 128
  category_name       -> it will store film category name | Varchar of size 25
  total_rentals       -> it will store the rental counts per film | Integer
  average_rental_rate -> it will store the average rental rate | Decimal with upto 2 decimal points.
  rental_quartile     -> it will store NTILE(4) results | Integer
*/

DROP TABLE IF EXISTS film_rental_analysis;

CREATE TABLE IF NOT EXISTS film_rental_analysis (
	analysis_id INT AUTO_INCREMENT PRIMARY KEY,
    film_title VARCHAR(128),
    category_name VARCHAR(25),
    total_rentals INT,
    average_rental_rate DECIMAL(5,2),
    rental_quartile INT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


/*
--------- PART B ---------

Purpose:
- Populate the analytical table with film rental metrics.

Tables Used:
- sakila.film
  sakila.category
  sakila.film_category
  sakila.inventory
  sakila.rental

How Dataset Supports Analysis:
- It combines rental statistics, category information, average pricing and quartile rankings into a single dataset for further analyses.
  The CTE is broken into two logical steps:
              (1) rental_counts  – aggregates total rentals per film and computes category average rental rate as a window function
              (2) NTILE(4)       – applied in the final SELECT on top of the CTE result

Attribute Derivation:
- Each attribute in the inserted row is derived as follows:
  film_title          -> Taken directly from sakila.film.title. No transformation applied
  category_name       -> Taken directly from sakila.category.name. Resolved via the film_category bridge table which maps each film_id to a category_id
  total_rentals       -> Derived by COUNT(r.rental_id) grouped by film_id. Each row in sakila.rental represents one rental event for one inventory item,
						 and they're captured via the inventory join before counting
  average_rental_rate -> Derived using AVG(f.rental_rate) as a window function partitioned by category_id. It computes across all films belonging to the 
						 same category. Then ROUND(..., 2) is applied to match the DECIMAL(4,2).
  rental_quartile     -> Derived using NTILE(4) OVER (ORDER BY total_rentals DESC) in the outer SELECT that reads from the CTE. It divides all films into 
						 4 equal-sized buckets based on rental counts. Quartile 1 being most rented films and quartile 4 contains least rented films.
						 Two-level query structure (CTE + outer SELECT) is required because NTILE() must operate on an already resolved total_rentals value.

*/


INSERT INTO sakila.film_rental_analysis
    (film_title, category_name, total_rentals, average_rental_rate, rental_quartile)
    
 -- Step 1: compute total rentals per film and category-level average rental rate as a window function
WITH rental_counts AS (

    SELECT
        f.title AS film_title,
        c.name AS category_name,
        COUNT(r.rental_id) AS total_rentals,
        ROUND(
            AVG(f.rental_rate) OVER (PARTITION BY c.category_id)
        , 2) AS average_rental_rate
    FROM sakila.film f
    JOIN sakila.film_category fc ON f.film_id = fc.film_id
    JOIN sakila.category c ON fc.category_id = c.category_id
    JOIN sakila.inventory i ON f.film_id = i.film_id
    JOIN sakila.rental r ON i.inventory_id = r.inventory_id
    GROUP BY f.film_id, f.title, c.category_id, c.name
)
-- Step 2: apply NTILE on top of the already-aggregated rental counts. DESC means quartile 1 = most rented, quartile 4 = least rented
SELECT
    film_title,
    category_name,
    total_rentals,
    average_rental_rate,
    NTILE(4) OVER (ORDER BY total_rentals DESC) AS rental_quartile
FROM rental_counts
ORDER BY total_rentals DESC;


/*
--------- PART C ---------

Purpose:
- Display the contents of the analytical dataset.

Table Used:
- sakila.film_rental_analysis

How Dataset Supports Analysis:
- The output demonstrates that the analytical table contains film-level rental metrics, category information, average rental rates 
  and quartile assignments. Ordering by rental_quartile ASC, total_rentals DESC gives high-performing films at the top.

Attribute Derivation:
- All values come directly from the INSERT above, no re-computation is needed here. Meaningful values in each attribute confirm that the 
dataset was populated correctly and is suitable for future analysis and visualization.
*/

SELECT analysis_id, film_title, category_name, total_rentals, average_rental_rate, rental_quartile
FROM sakila.film_rental_analysis
ORDER BY rental_quartile ASC, total_rentals DESC ;
 
