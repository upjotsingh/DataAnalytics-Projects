-- Purpose: Retrieve all countries in World Database
-- Table - Country
-- Filetring logic - No WHERE clause - All rows are returned
-- Using SELECT NAME 
--    returns all the countries in World database

SELECT Name
FROM world.country;

-- Purpose: Return all countries located in Europe.
-- Table involved: country
-- Filtering logic: WHERE Continent = 'Europe' restricts results
--   to rows whose Continent column matches the string 'Europe'.
-- Why it satisfies the requirement: Every country whose
--  Continent value is 'Europe' is included and no non-European
--  country is returned.

SELECT 
    Name, Continent
FROM
    world.country
WHERE
    Continent = 'Europe';

-- Purpose is to  Return all countries where English is an official
--   language spoken by 70% or more of the population.
-- Table involved: countrylanguage
-- Filtering logic: Three conditions are combined with AND:
--   1. Language = 'English'  
--   2. IsOfficial = 'T'      — 
--   3. Percentage >= 70      
-- Why it satisfies the requirement: The combination of all
--   three conditions ensures only countries where English is
--   both official AND dominant (>= 70 %) are returned.

SELECT *
FROM world.countrylanguage
WHERE Language = 'English'
  AND IsOfficial = 'T'
  AND Percentage >= 70;
  
-- Purpose: Return all countries that gained independence during
--   the 18th century (years 1700 – 1799 inclusive).
-- Table involved: country
-- Filtering logic: BETWEEN 1700 AND 1799 on the IndepYear
--   column selects only rows whose independence year falls
--   within that century. 
-- Why it satisfies the requirement: The 18th century spans
--   1700–1799; BETWEEN is inclusive on both ends, so every
--   country that achieved independence in that range is returned
--   and no other century is included.

SELECT Name
FROM world.country
WHERE IndepYear BETWEEN 1700 AND 1799;

-- Purpose: Return specific cities in the Indian state of Punjab
--   and Delhi, displaying Name, CountryCode, and District,
--   matching the exact dataset provided in the assignment.
-- Table involved: city
-- Filtering logic: WHERE CountryCode = 'IND' limits rows to India, and AND District IN ('Punjab', 'Delhi') further
--   restricts to the two districts that contain all cities listed in the required output.
-- Why it satisfies the requirement: All ten cities in the required dataset belong to India and are located in either
--   the Punjab or Delhi district. Selecting only Name,CountryCode, and District matches the exact columns shown
--   in the assignment table.

SELECT Name, CountryCode, District
FROM world.city
WHERE CountryCode = 'IND'
  AND District IN ('Punjab', 'Delhi');
