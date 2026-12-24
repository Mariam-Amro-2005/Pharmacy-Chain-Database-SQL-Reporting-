# Dawaya Pharmacy — Data Modernization & Analytics

Migration of Dawaya Pharmacy's legacy flat-file sales spreadsheet (`data/flat_sales_export.csv`) to a normalized **Third Normal Form (3NF)** PostgreSQL relational database, complete with ERD source (`docs/erd.dbml`), normalization justification (`docs/normalization_and_design.md`), DDL/migration SQL scripts, and analytical queries answering all 10 business questions.

## Repository Structure

```text
sprint-project/
├── data/
│   └── flat_sales_export.csv               # Raw Q3 2026 sales export (573 rows)
├── docs/
│   ├── erd.dbml                            # DBML source for Crow's Foot ERD on dbdiagram.io
│   ├── normalization_and_design.md         # 1NF -> 2NF -> 3NF decomposition & data-cleaning decisions
│   ├── business_questions.md               # All 10 analytical SQL queries + business insights
│   ├── data_dictionary.md                  # Client data dictionary & reference data (BR-07 / PH-0113)
│   └── Dawaya_Database_Architecture_and_Insights.pdf
├── scripts/
│   ├── schema.sql                          # PostgreSQL 3NF DDL (7 tables, SERIAL PKs, FKs, constraints)
│   ├── seed.sql                            # Self-contained staging, cleaning, and 3NF migration script
│   └── queries.sql                         # All 10 PostgreSQL analytical queries (no CTEs / window functions)
├── my-notes.md                             # Initial normalization draft notes
├── Requirements.md                         # Project brief and grading rubric
└── README.md
```

## Quick Start (PostgreSQL / `psql`)

1. Create a database in PostgreSQL:
   ```sql
   CREATE DATABASE dawaya;
   ```
2. Run the schema, migration, and analytical queries in order:
   ```bash
   psql -U postgres -d dawaya -v ON_ERROR_STOP=1 -f scripts/schema.sql
   psql -U postgres -d dawaya -v ON_ERROR_STOP=1 -f scripts/seed.sql
   psql -U postgres -d dawaya -v ON_ERROR_STOP=1 -f scripts/queries.sql
   ```

## Verified Post-Migration Row Counts

| Table | Rows | Notes |
| :--- | ---: | :--- |
| `branches` | 7 | 6 active Q3 branches + `BR-07` Dawaya New Capital |
| `pharmacists` | 13 | 12 Q3 pharmacists + `PH-0113` Mai Hossam (`BR-07`) |
| `customers` | 95 | Unique loyalty customers with standardized `01XXXXXXXXX` phones |
| `categories` | 9 | Product categories |
| `products` | 32 | Catalog SKUs with current official list prices (post-15 Aug 2026) |
| `sales` | 281 | Checkout headers (`customer_id` is `NULL` for guest checkouts) |
| `sale_items` | 571 | Deduplicated line items (2 exact duplicate rows removed; 4 line totals corrected via generated column) |

## Generating the ERD

Copy the contents of `docs/erd.dbml` into [dbdiagram.io](https://dbdiagram.io/d) to render and export the Crow's Foot Entity-Relationship Diagram for the final PDF report.
