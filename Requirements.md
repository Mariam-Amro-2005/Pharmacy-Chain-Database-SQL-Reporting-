# Dawaya Pharmacy - Data Modernization & Analytics Engagement

From: Tarek El-Sayed — VP of Operations, Dawaya Pharmacy

## Project Overview

**Company Background:**

Dawaya Pharmacy is a fast-growing Egyptian pharmacy chain with branches in Cairo, Giza, Alexandria and Mansoura. We specialize in prescription medications, retail health products, and personalized customer care. Over the past two years, we have expanded from 2 to 7 branches, significantly increasing our daily transaction volume and customer base.

**The Business Problem:**

Our current data infrastructure relies entirely on flat file systems. All daily operations—including sales, inventory tracking, customer details, and pharmacist shifts—are recorded in a single, massive spreadsheet. This approach has resulted in severe data silos and redundancy. Just last week, a discrepancy caused by update anomalies resulted in a EGP 180,000 billing error because product prices were updated inconsistently across rows. Our data is not atomic, and we have zero automated safeguards to enforce data integrity.

**Engagement Objectives & Success Criteria:**

We are engaging you to migrate our data operations to a modern Database Management System (DBMS). Success for this engagement involves designing a complete, normalized Entity Relationship Diagram (ERD) from our flat files, creating the physical schema in PostgreSQL, migrating the historical data, and proving the system's value by extracting key business intelligence. We need to see that this new system will prevent future anomalies and allow us to query multi-dimensional insights reliably.

**Constraints & Guidelines:**

Due to budget constraints, this initial engagement is capped at 10 hours of consultant time. You must use open-source PostgreSQL installed locally on your own computer (Windows, macOS or Linux); no cloud provisioning is needed. No advanced Business Intelligence tools (like Tableau or PowerBI) or complex SQL features (like window functions or CTEs) are permitted at this stage—all analytical reporting must be derived using fundamental SQL joins and aggregations.

## Proposed Technology Stack

- PostgreSQL
- psql (PostgreSQL Command Line Interface)
- Terminal / Command Prompt
- ERD Diagramming Tools (e.g., draw.io, dbdiagram.io, Lucidchart)

## Scope of Work

| Technology | Task |
| --- | --- |
| PostgreSQL | [Relational vs Non-relational Databases]: Write a brief executive summary (1-2 paragraphs) in the final report explaining why a relational database is the correct architectural choice for Dawaya's transactional sales data compared to their existing flat file systems, explicitly referencing data silos and redundancy. |
| ERD Diagramming Tools | [From Business Scenario to ERD Design]: Design a conceptual Entity-Relationship Diagram (ERD) that accurately maps the following entities: branches, products, categories, customers, sales, sale items, and pharmacists. Include primary and foreign keys. |
| PostgreSQL | [Database Normalization and Design Principles]: Normalize the provided `flat_sales_export.csv` data structure to Third Normal Form (3NF). Document the decomposition process in the report, justifying how it resolves existing update and insert anomalies. |
| PostgreSQL | [Schema Definition and Table Management (DDL)]: Write a SQL script (`schema.sql`) using standard DDL commands to create all tables defined in your 3NF ERD, explicitly defining SERIAL primary keys, foreign keys, and appropriate atomic data types. |
| psql | [CRUD Operations and Basic Query Enhancements]: Develop a data migration SQL script (`seed.sql`) to load the denormalized data from `flat_sales_export.csv` into the newly created normalized PostgreSQL tables using standard INSERT commands and basic data manipulation. |
| PostgreSQL | [Filtering and Sorting Data (SQL)]: Write SQL queries to answer the first 3 business questions in `business_questions.md` by applying WHERE clauses, logical operators, and ORDER BY sorting, and provide a one-sentence business insight for each result. |
| PostgreSQL | [Aggregation and Analytics in SQL]: Write SQL queries to answer questions 4-6 in `business_questions.md` by utilizing GROUP BY, HAVING, and aggregate functions (SUM, COUNT, AVG), providing a short business insight for each query result. |
| PostgreSQL | [Joining Tables]: Write SQL queries to answer questions 7-10 in `business_questions.md` by constructing INNER and LEFT joins across 3 or more tables, utilizing table aliases, and appending a brief business insight summarizing the findings. |

## Acceptance Criteria

- All SQL scripts must be strictly compliant with PostgreSQL syntax and execute without errors via the psql CLI.
- The final database schema must strictly enforce referential integrity; no orphaned records or missing foreign keys are permitted after running the seed script.
- The ERD must clearly indicate 1:1, 1:N, or M:N cardinalities using standard visual notation (e.g., Crow's Foot).
- The PDF report must be formatted professionally for an executive audience, seamlessly combining technical architecture justification, visual diagrams, and analytical insights.

## Expected Deliverables

- A GitHub repository link containing the SQL scripts (schema.sql, seed.sql, queries.sql).
- A PDF report (Dawaya_Database_Architecture_and_Insights.pdf) containing the relational DB justification, ERD, 3NF normalization justification, and answers/insights for the 10 business questions.
- A compressed file (dawaya_project_deliverables.zip) containing all project files (SQL scripts, PDF report, data dictionary, and starter CSV).

## Expected Submission Tree

```text
dawaya_project_deliverables/
├── scripts/
│   ├── schema.sql
│   ├── seed.sql
│   └── queries.sql
├── docs/
│   ├── Dawaya_Database_Architecture_and_Insights.pdf
│   ├── data_dictionary.md
│   └── business_questions.md
├── data/
│   └── flat_sales_export.csv
└── README.md
```

## Reference Materials

- [PostgreSQL CREATE TABLE Documentation](https://www.postgresql.org/docs/current/sql-createtable.html) -
Official PostgreSQL documentation on creating tables and defining constraints.

- [Database Normalization Explained](https://en.wikipedia.org/wiki/Database_normalization)  -
A comprehensive guide to database normalization up to Third Normal Form (3NF).

## Starter Files from the Client

Work from these files (also attached to this assignment):

- flat_sales_export.csv
- business_questions.md
- data_dictionary.md

## Grading Rubric

| Area | Points | Description |
| --- | --- | --- |
| Database concepts | 10 pts | Clear reasoning for a relational model over the spreadsheet. |
| ERD | 20 pts | Correct entities, relationships and cardinalities. |
| Normalization | 15 pts | 3NF reached and justified from the flat export. |
| DDL & loading | 20 pts | Keys, constraints and a working load of the provided data. |
| SQL answers | 25 pts | All ten questions answered correctly with filters, aggregation and joins. |
| Insights & report | 10 pts | Short business insight per answer; clean report. |
| Total | 100 pts | Pass mark: 60 / 100 |

Submit the link (with view access) to your work, a PDF case study, and one compressed file with your exports and any working files.
