# Dawaya Pharmacy — Data Modernization & Analytics

This repository contains the PostgreSQL database architecture, legacy data migration pipeline, and Q3 2026 operational analytics suite developed for **Dawaya Pharmacy**. It replaces the chain's legacy flat-file sales spreadsheet (`data/flat_sales_export.csv`) with a normalized **Third Normal Form (3NF)** relational database designed to eliminate update anomalies, enforce referential integrity, and support reliable multi-branch reporting.

---

## Repository Structure

```text
sprint-project/
├── data/
│   └── flat_sales_export.csv                       # Legacy Q3 2026 sales export (573 rows)
├── docs/
│   ├── Dawaya_Database_Architecture_and_Insights.md # Executive architecture & insights report (Markdown source)
│   ├── Dawaya_Database_Architecture_and_Insights.pdf# Final executive report (PDF)
│   ├── Dawaya_Database_ERD.png                     # Crow's Foot Entity-Relationship Diagram (PNG)
│   ├── Dawaya_Database_ERD.pdf                     # Crow's Foot Entity-Relationship Diagram (PDF)
│   ├── erd.dbml                                    # DBML diagram source (dbdiagram.io)
│   ├── normalization_and_design.md                 # 3NF decomposition and data quality governance brief
│   ├── business_questions.md                       # Q3 2026 analytical queries and business insights
│   └── data_dictionary.md                          # Legacy export schema and reference data
├── scripts/
│   ├── schema.sql                                  # PostgreSQL 3NF DDL (7 tables, constraints, indexes)
│   ├── seed.sql                                    # Portable \copy staging, cleansing, and 3NF load script
│   └── queries.sql                                 # Operational and executive reporting queries (Q1–Q10)
└── README.md
```

---

## Deployment & Execution (`psql`)

All SQL scripts comply strictly with standard PostgreSQL syntax and were verified on **PostgreSQL 18.2**.

1. **Create the target database:**
   ```sql
   CREATE DATABASE dawaya;
   ```

2. **Execute the schema, migration, and analytics scripts from the repository root directory:**
   ```bash
   psql -U postgres -d dawaya -v ON_ERROR_STOP=1 -f scripts/schema.sql
   psql -U postgres -d dawaya -v ON_ERROR_STOP=1 -f scripts/seed.sql
   psql -U postgres -d dawaya -v ON_ERROR_STOP=1 -f scripts/queries.sql
   ```

> **Note on Portability:** `scripts/seed.sql` loads `data/flat_sales_export.csv` using `psql`'s client-side `\copy` meta-command with a cross-platform relative path. Always run the `psql` command from the **repository root directory** so the relative path resolves consistently on Windows, macOS, and Linux without requiring server-side superuser file access.

---

## Verified Post-Migration Summary

Running `scripts/schema.sql` followed by `scripts/seed.sql` produces the following verified row counts with **zero orphaned foreign keys** and **zero line-total arithmetic discrepancies**:

| Table | Row Count | Description |
| :--- | ---: | :--- |
| `branches` | 7 | Six active Q3 branches plus `BR-07` (Dawaya New Capital, opened 1 Oct 2026) |
| `pharmacists` | 13 | Twelve Q3 pharmacists plus `PH-0113` (Mai Hossam, assigned to `BR-07`) |
| `customers` | 95 | Unique loyalty program members with standardized `01XXXXXXXXX` mobile numbers |
| `categories` | 9 | Standardized product categories |
| `products` | 32 | Master catalog SKUs holding current official list prices (reflecting 15 Aug 2026 revisions) |
| `sales` | 281 | Checkout headers (`customer_id` is `NULL` for walk-in guest checkouts) |
| `sale_items` | 571 | Deduplicated line items (2 exact duplicate lines removed; 4 arithmetic errors resolved automatically) |

---

## Architecture & Reporting Artifacts

- **Executive Report:** [Dawaya_Database_Architecture_and_Insights.md](docs/Dawaya_Database_Architecture_and_Insights.md)
- **Entity-Relationship Diagram:** [Dawaya_Database_ERD.png](docs/Dawaya_Database_ERD.png) · [Dawaya_Database_ERD.pdf](docs/Dawaya_Database_ERD.pdf) · [erd.dbml](docs/erd.dbml)
- **Normalization & Data Quality Brief:** [normalization_and_design.md](docs/normalization_and_design.md)
- **Operational Analytics & Insights:** [business_questions.md](docs/business_questions.md)
- **CLI Execution Verification:** [schema-successful-run.png](docs/schema-successful-run.png) · [seed-successful-run.png](docs/seed-successful-run.png) · [queries-successful-run.png](docs/queries-successful-run.png)
