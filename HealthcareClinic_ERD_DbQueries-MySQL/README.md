# Healthcare Clinic ER Diagram & World Database SQL Queries

An ER diagram for a healthcare clinic system and MySQL queries on the
World sample database. Completed as part of the Master of Data Analytics
program at the University of Niagara Falls Canada.

## Part 1: Healthcare Clinic ER Diagram
Entities: doctors, patients, appointments, medical services, equipment.

- Many-to-many: doctor–service, appointment–service,
  appointment–equipment, service–equipment
- One-to-many: patient–appointment, doctor–appointment
- Design decision: rejected "any doctor can perform any service"
  to protect data integrity

![ER Diagram](outputs/er_diagram.png)

## Part 2: MySQL Queries (World Database)
File: [`world_database_queries.sql`](world_database_queries.sql)

| # | Task | Technique |
|---|------|-----------|
| 1 | List all countries | `SELECT` |
| 2 | Countries in Europe | `WHERE` |
| 3 | Countries where English is official and spoken by 70%+ | `WHERE` + `AND` |
| 4 | Countries independent in the 18th century | `BETWEEN` |
| 5 | Cities in Punjab and Delhi, India | `WHERE` + `IN` |

Each query includes comments explaining its purpose, table, filtering
logic, and why it meets the requirement.

[View query outputs (PDF)](outputs/MySQL_Query_Outputs.pdf)

## Tools
MySQL, MySQL Workbench, ER modeling
