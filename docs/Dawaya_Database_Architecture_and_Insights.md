# Dawaya Pharmacy
## Database Architecture Modernization & Q3 2026 Operational Insights

**Prepared for:** Tarek El-Sayed, VP of Operations — Dawaya Pharmacy  
**Engagement Scope:** Relational Database Architecture (3NF), Legacy Data Migration, and Commercial Analytics  
**Reporting Period:** 1 July – 30 September 2026 (plus 1 October 2026 `BR-07` Onboarding)  
**Technology Stack:** PostgreSQL 18.2 (`psql`), DBML / Crow's Foot ERD  
**Reporting Currency:** Egyptian Pounds (EGP)

---

## 1. Executive Summary: Relational Architecture vs. Legacy Flat Files

As Dawaya Pharmacy expanded from two to seven branches across Cairo, Giza, Alexandria, Mansoura, and the New Administrative Capital, continuing to operate on a single shared flat-file spreadsheet has created unacceptable financial and operational risk. Flat files inherently breed **data silos and massive data redundancy**: every time a customer checks out with four products, the same branch address, pharmacist name, and customer contact details are duplicated across four separate rows. Because spreadsheets lack structural constraints or atomic field enforcement, staff inadvertently introduce inconsistent spellings, conflicting phone formats, duplicate line pastes, and arithmetic errors—a fragility that directly materialized in Dawaya's recent **EGP 180,000 billing discrepancy** when product prices were updated inconsistently across rows.

Migrating Dawaya's transactional sales operations to a **relational Database Management System (PostgreSQL)** resolves these risks at the architectural level. By separating master entities (`branches`, `pharmacists`, `customers`, `categories`, `products`) from transactional records (`sales`, `sale_items`) and connecting them via strictly enforced primary and foreign keys, PostgreSQL establishes a single source of truth with ACID transactional guarantees. A price revision in the product catalog updates exactly one record without corrupting historical receipts; referential integrity prevents orphaned records; automated `CHECK` and `UNIQUE` constraints stop bad data at the point of entry; and multi-branch executive analytics become instantaneously reproducible across the entire chain.

---

## 2. Conceptual & Logical Architecture (Entity-Relationship Diagram)

The modernized schema models Dawaya's operations across **seven normalized entities** connected through explicit `1:N`, `0..1:N`, and `M:N` (resolved via `sale_items`) relationships using Crow's Foot notation.

![Dawaya Pharmacy 3NF Entity-Relationship Diagram](Dawaya_Database_ERD.png)

### Entity & Relationship Summary

| Entity | Surrogate PK | Natural Unique Key | Foreign Keys | Cardinality & Business Rule |
| :--- | :--- | :--- | :--- | :--- |
| **`branches`** | `branch_id` (`SERIAL`) | `branch_code` (`BR-01`–`BR-07`) | — | One branch employs many pharmacists (`1:N`) and processes many sales (`1:N`). |
| **`pharmacists`** | `pharmacist_id` (`SERIAL`) | `pharmacist_code` (`PH-0101`–`PH-0113`) | `branch_id -> branches` | Each pharmacist is assigned to one home branch (`N:1`) and handles zero or more sales (`1:N`). |
| **`customers`** | `customer_id` (`SERIAL`) | `customer_code` (`CU-*`) | — | Each loyalty member may have zero or more sales (`0..1:N`); walk-in guests leave `sales.customer_id` `NULL`. |
| **`categories`** | `category_id` (`SERIAL`) | `category_name` | — | One category classifies many catalog products (`1:N`). |
| **`products`** | `product_id` (`SERIAL`) | `product_sku` (`SKU-1001`–`SKU-1032`) | `category_id -> categories` | Each product belongs to one category (`N:1`) and stores its current official list price (`unit_price`). |
| **`sales`** | `sale_id` (`SERIAL`) | `transaction_code` (`TXN-*`) | `branch_id`, `pharmacist_id`, `customer_id` (`NULL`) | Checkout header capturing timestamp, branch, pharmacist, optional loyalty customer, and payment channel (`Cash`, `Card`, `InstaPay`). |
| **`sale_items`** | `sale_item_id` (`SERIAL`) | `(sale_id, product_id)` | `sale_id -> sales`, `product_id -> products` | Associative table resolving the `M:N` relationship between `sales` and `products`; freezes `unit_price_at_sale` and auto-computes `line_total`. |

---

## 3. Third Normal Form (3NF) Decomposition & Data Quality Governance

### 3.1 Normalization Walkthrough (`0NF` → `3NF`)

The legacy export (`data/flat_sales_export.csv`) combined all 17 attributes into one unnormalized table (`573` rows). Decomposition proceeded systematically through three normal forms:

1. **First Normal Form (`1NF`) — Atomicity & Deduplication:**
   - Removed two exact double-pasted lines (`TXN-7199`/`SKU-1009` and `TXN-7426`/`SKU-1032`), establishing **571 unique line items** across **281 checkouts**.
   - Split composite `branch_address` values into atomic `street_address` and `city` columns for clean regional reporting.
   - Normalized all 95 Egyptian mobile numbers from mixed formats (`+20 1X XXXX XXXX` and `01XXXXXXXXX`) into one canonical 11-digit format (`01XXXXXXXXX`).
   - Established `(transaction_id, product_id)` as the composite candidate key of the flat relation.
2. **Second Normal Form (`2NF`) — Elimination of Partial Dependencies:**
   - Separated checkout-level attributes depending only on `transaction_id` into **`sales`**.
   - Separated catalog attributes depending only on `product_id` into **`products`**.
   - Retained line-level attributes depending on the full composite key (`unit_price_at_sale`, `quantity_sold`) in **`sale_items`**.
3. **Third Normal Form (`3NF`) — Elimination of Transitive & Derived Dependencies:**
   - Extracted **`categories`** (`product_id -> category_name`), **`branches`** (`transaction_id -> branch_id -> address`), **`pharmacists`** (`transaction_id -> pharmacist_id -> name`), and **`customers`** (`transaction_id -> customer_id -> name, phone`) into standalone master tables.
   - Removed manually entered `total_line_price` (a derived dependency on `{unit_price_at_sale, quantity_sold}`) and implemented `sale_items.line_total` as a PostgreSQL **`GENERATED ALWAYS AS (unit_price_at_sale * quantity_sold) STORED`** column.
   - Retained `branch_id` on both `pharmacists` (assigned home branch, enabling zero-sale reporting for `BR-07` / `PH-0113`) and `sales` (physical point of sale, protecting historical branch revenue if staff later transfer branches).

### 3.2 How 3NF Eliminates Operational Anomalies
- **Update Anomalies Resolved:** Updating a product's price in `products.unit_price` modifies a single row and never alters historical invoices frozen in `sale_items.unit_price_at_sale`—eliminating the root cause of Dawaya's EGP 180,000 billing error.
- **Insertion Anomalies Resolved:** New branches and staff—such as **Dawaya New Capital (`BR-07`)** and **Mai Hossam (`PH-0113`)**—can be onboarded directly into `branches` and `pharmacists` prior to processing their first sale.
- **Deletion Anomalies Resolved:** Voiding a checkout (`sales` / `sale_items`) never deletes master records for loyalty customers, products, or pharmacists (`ON DELETE RESTRICT`).

### 3.3 Legacy Data Quality Audit & Remediation Summary

| Data Quality Issue | Audit Findings in `flat_sales_export.csv` | Automated Remediation (`schema.sql` & `seed.sql`) |
| :--- | :--- | :--- |
| **Inconsistent Spellings** | `BR-01` had 2 address spellings (100 vs. 23 rows); `PH-0102` appeared as `Mohamed Saber` (33) and `Mohammed Saber` (7); 4 SKUs (`SKU-1001`, `SKU-1007`, `SKU-1010`, `SKU-1029`) had inconsistent names. | Standardized every record to its canonical full label keyed by business code prior to master-table insertion. Master-table FKs prevent future free-text entry. |
| **Mixed Phone Formats** | 45 of 95 loyalty customers had both `01XXXXXXXXX` (381 rows) and `+20 1X XXXX XXXX` (68 rows). | Stripped formatting and converted leading `20` to `0` into canonical `01XXXXXXXXX`; enforced via `UNIQUE` and `CHECK (customer_phone ~ '^01[0125][0-9]{8}$')`. |
| **Official Price Updates vs. Manual Till Overrides** | **5 official list price increases on 15 Aug 2026:** `SKU-1004` (172→188), `SKU-1008` (312→336), `SKU-1012` (925→990), `SKU-1014` (610→655), `SKU-1029` (455→489).<br>**5 single-row till overrides/typos:** `TXN-7226`/`SKU-1021` (94.60 vs. 86.00), `TXN-7305`/`SKU-1013` (54.00 vs. 540.00), `TXN-7313`/`SKU-1006` (6.40 vs. 64.00), `TXN-7326`/`SKU-1017` (23.60 vs. 236.00), `TXN-7463`/`SKU-1015` (34.50 vs. 345.00). | `products.unit_price` dynamically derives each SKU's **current official catalog price** (latest recurring price), capturing all 15 Aug revisions while excluding one-off till anomalies.<br>`sale_items.unit_price_at_sale` preserves the **exact billed till price** for full accounting auditability and finance exception review. |
| **Line-Total Arithmetic Errors** | 4 rows had mistyped totals (`TXN-7079`: 34 vs. 54; `TXN-7265`: 1,270 vs. 1,220; `TXN-7301`: 366 vs. 316; `TXN-7440`: 469 vs. 489). | Discarded manual CSV totals; PostgreSQL `GENERATED ALWAYS AS` recomputes every `line_total` automatically. |
| **Duplicate Pasted Lines** | 2 exact duplicate rows (`TXN-7199`/`SKU-1009` and `TXN-7426`/`SKU-1032`). | Deduplicated via `SELECT DISTINCT` during load; `UNIQUE (sale_id, product_id)` blocks future duplicate line items. |
| **Pre-Launch Branch Data** | `BR-07` (Dawaya New Capital) and `PH-0113` (Mai Hossam) opened 1 Oct 2026 with zero Q3 sales. | Loaded directly into `branches` and `pharmacists` during migration. |

---

## 4. Physical Implementation & Migration Verification

- **Schema Definition (`scripts/schema.sql`):** Creates all seven tables with `SERIAL` primary keys, `UNIQUE NOT NULL` natural codes, foreign keys (`ON UPDATE CASCADE`, `ON DELETE RESTRICT` / `CASCADE` on `sale_items`), domain `CHECK` constraints (`payment_method`, positive prices/quantities, Egyptian mobile regex), generated `line_total`, and foreign-key indexes.
- **Portable ETL Migration (`scripts/seed.sql`):** Executes atomically inside a `BEGIN ... COMMIT` transaction. Uses `psql`'s client-side `\copy` meta-command with a cross-platform relative path (`'data/flat_sales_export.csv'`) into a temporary staging table (`ON COMMIT DROP`), applies SQL cleansing `UPDATE` rules, populates all seven tables in foreign-key dependency order, and appends `BR-07` / `PH-0113`.

### Verified Post-Migration Integrity Audit (PostgreSQL 18.2)

| Table | Verified Rows | Integrity Check | Result |
| :--- | ---: | :--- | ---: |
| `branches` | 7 | Orphaned `pharmacists.branch_id` | **0** |
| `pharmacists` | 13 | Orphaned `products.category_id` | **0** |
| `customers` | 95 | Orphaned `sales` foreign keys (`branch`, `pharmacist`, `customer`) | **0** |
| `categories` | 9 | Orphaned `sale_items` foreign keys (`sale`, `product`) | **0** |
| `products` | 32 | Arithmetic mismatches (`line_total <> unit_price_at_sale * quantity_sold`) | **0** |
| `sales` | 281 | Total verified Q3 2026 chain revenue | **EGP 216,201.60** |
| `sale_items` | 571 | Deduplicated line items (from 573 raw CSV rows) | **571** |

---

## 5. Q3 2026 Operational Analytics & Executive Insights

All ten analytical reports in `scripts/queries.sql` are built strictly with fundamental PostgreSQL `WHERE`, `ORDER BY`, `GROUP BY`, `HAVING`, aggregate functions, and multi-table `INNER`/`LEFT` joins—with zero CTEs or window functions.

### Part 1 — Operational Filtering & Controls

#### Q1. Products Priced Above EGP 300 (Current Official Catalog)

| SKU | Product Name | Category | Current Price (EGP) |
| :--- | :--- | :--- | ---: |
| `SKU-1027` | La Roche-Posay Anthelios SPF50 | Skin Care | 1,120.00 |
| `SKU-1012` | Lantus SoloStar Pen | Diabetes | 990.00 |
| `SKU-1028` | Eucerin Urea Lotion 250ml | Skin Care | 705.00 |
| `SKU-1014` | Centrum Adults 30 Tabs | Vitamins & Supplements | 655.00 |
| `SKU-1026` | CeraVe Moisturising Cream 340g | Skin Care | 655.00 |
| `SKU-1030` | Similac Gold 1 (400g) | Baby Care | 598.00 |
| `SKU-1013` | Accu-Chek Test Strips 50 | Diabetes | 540.00 |
| `SKU-1029` | Pampers Size 4 (52 pcs) | Baby Care | 489.00 |
| `SKU-1015` | Omega-3 1000mg 30 Caps | Vitamins & Supplements | 345.00 |
| `SKU-1008` | Lipitor 20mg 30 Tabs | Cardiovascular | 336.00 |

```sql
SELECT p.product_sku, p.product_name, c.category_name, p.unit_price
FROM products p
INNER JOIN categories c ON c.category_id = p.category_id
WHERE p.unit_price > 300
ORDER BY p.unit_price DESC, p.product_name ASC;
```

> **Executive Insight:** Ten of Dawaya's 32 SKUs exceed EGP 300, led by La Roche-Posay Anthelios SPF50 (EGP 1,120.00) and Lantus SoloStar Pen (EGP 990.00). Skin Care commands three of the top five positions, establishing dermocosmetics and chronic diabetes therapy as Dawaya's highest-ticket product lines.

---

#### Q2. Dawaya Heliopolis Transactions — August 2026 (`21` Transactions)

*Summary Breakdown (August 2026, newest `TXN-7362` on `2026-08-31 15:01` to oldest `TXN-7205` on `2026-08-04 18:52`):*
- **By Payment Channel:** Cash: **13** (62%) · Card: **5** (24%) · InstaPay: **3** (14%)
- **By Pharmacist:** Amina Mansour: **12** (57%) · Mohamed Saber: **9** (43%)

```sql
SELECT s.transaction_code, s.sale_date, ph.pharmacist_name, s.payment_method
FROM sales s
INNER JOIN branches b ON b.branch_id = s.branch_id
INNER JOIN pharmacists ph ON ph.pharmacist_id = s.pharmacist_id
WHERE b.branch_name = 'Dawaya Heliopolis'
  AND s.sale_date >= '2026-08-01 00:00:00'
  AND s.sale_date <  '2026-09-01 00:00:00'
ORDER BY s.sale_date DESC;
```

> **Executive Insight:** Dawaya Heliopolis processed 21 transactions in August 2026, with Cash representing 62% of volume versus 24% Card and 14% InstaPay. Shift workload remained well balanced between Amina Mansour (12) and Mohamed Saber (9), while cash dominance highlights clear room to expand digital payment adoption.

---

#### Q3. Walk-In Cash Checkouts at Nasr City & Dokki (`11` Transactions)

| Transaction | Date & Time | Branch | Payment |
| :--- | :--- | :--- | :--- |
| `TXN-7100` | 2026-07-18 19:11 | Dawaya Nasr City | Cash |
| `TXN-7182` | 2026-07-31 20:46 | Dawaya Nasr City | Cash |
| `TXN-7189` | 2026-08-02 13:43 | Dawaya Nasr City | Cash |
| `TXN-7211` | 2026-08-06 16:33 | Dawaya Nasr City | Cash |
| `TXN-7249` | 2026-08-11 17:06 | Dawaya Nasr City | Cash |
| `TXN-7313` | 2026-08-22 18:51 | Dawaya Dokki | Cash |
| `TXN-7326` | 2026-08-24 18:51 | Dawaya Nasr City | Cash |
| `TXN-7471` | 2026-09-18 15:40 | Dawaya Dokki | Cash |
| `TXN-7488` | 2026-09-20 21:31 | Dawaya Nasr City | Cash |
| `TXN-7501` | 2026-09-23 11:40 | Dawaya Dokki | Cash |
| `TXN-7544` | 2026-09-29 16:11 | Dawaya Nasr City | Cash |

```sql
SELECT s.transaction_code, s.sale_date, b.branch_name, s.payment_method
FROM sales s
INNER JOIN branches b ON b.branch_id = s.branch_id
WHERE s.customer_id IS NULL
  AND s.payment_method = 'Cash'
  AND (b.branch_name = 'Dawaya Nasr City' OR b.branch_name = 'Dawaya Dokki')
ORDER BY s.sale_date ASC;
```

> **Executive Insight:** Eleven walk-in cash checkouts occurred across the two branches, concentrated heavily at Dawaya Nasr City (8 of 11) versus Dawaya Dokki (3 of 11). Because 9 of the 11 took place after 15:00, prompting loyalty enrollment at the till during afternoon and evening shifts in Nasr City offers an immediate conversion opportunity.

---

### Part 2 — Revenue & Volume Aggregations

#### Q4. High-Volume Branches (> 35 Transactions)

| City | Branch Code | Branch Name | Transactions | Total Revenue (EGP) |
| :--- | :--- | :--- | ---: | ---: |
| Cairo | `BR-03` | Dawaya Nasr City | 72 | 56,864.60 |
| Cairo | `BR-01` | Dawaya Heliopolis | 63 | 49,893.60 |
| Cairo | `BR-02` | Dawaya Maadi | 49 | 35,476.00 |
| Mansoura | `BR-06` | Dawaya Mansoura | 38 | 30,500.00 |

```sql
SELECT b.city, b.branch_code, b.branch_name,
       COUNT(DISTINCT s.sale_id) AS transaction_count,
       SUM(si.line_total)        AS total_revenue
FROM branches b
INNER JOIN sales s ON s.branch_id = b.branch_id
INNER JOIN sale_items si ON si.sale_id = s.sale_id
GROUP BY b.branch_id
HAVING COUNT(DISTINCT s.sale_id) > 35
ORDER BY total_revenue DESC;
```

> **Executive Insight:** Four of the six active branches surpassed 35 transactions—all three Cairo branches plus Mansoura—collectively delivering EGP 172,734.20 (~80% of chain revenue). Dokki (26 checkouts) and Smouha (33 checkouts) fell below the threshold and merit localized footfall initiatives.

---

#### Q5. High-Demand Product Categories (> 90 Units Sold)

| Category | Total Units Sold | Avg. Billed Unit Price (EGP) | Total Revenue (EGP) |
| :--- | ---: | ---: | ---: |
| Cold & Flu | 137 | 55.52 | 7,561.60 |
| Baby Care | 124 | 369.96 | 44,270.00 |
| Vitamins & Supplements | 114 | 354.16 | 41,858.60 |
| Pain Relief | 102 | 63.14 | 6,570.00 |
| Diabetes | 96 | 433.29 | 35,501.00 |
| Cardiovascular | 91 | 155.83 | 13,776.00 |

```sql
SELECT c.category_name,
       SUM(si.quantity_sold)                AS total_quantity_sold,
       ROUND(AVG(si.unit_price_at_sale), 2) AS avg_unit_price,
       SUM(si.line_total)                   AS total_revenue
FROM categories c
INNER JOIN products p ON p.category_id = c.category_id
INNER JOIN sale_items si ON si.product_id = p.product_id
GROUP BY c.category_id
HAVING SUM(si.quantity_sold) > 90
ORDER BY total_quantity_sold DESC;
```

> **Executive Insight:** Six of nine categories surpassed 90 units sold: Cold & Flu (137 units, EGP 7,561.60) and Pain Relief (102 units, EGP 6,570.00) act as high-frequency traffic drivers, whereas Baby Care (EGP 44,270.00), Vitamins & Supplements (EGP 41,858.60), and Diabetes (EGP 35,501.00) combine strong volume with premium pricing to power chain revenue.

---

#### Q6. Top-Performing Pharmacists (> EGP 15,000 Revenue)

| City | Branch | Code | Pharmacist Name | Transactions | Total Revenue (EGP) | Avg. Transaction Value (EGP) |
| :--- | :--- | :--- | :--- | ---: | ---: | ---: |
| Cairo | Dawaya Heliopolis | `PH-0101` | Amina Mansour | 43 | 31,348.00 | 729.02 |
| Cairo | Dawaya Nasr City | `PH-0106` | Mostafa Ramadan | 37 | 29,635.00 | 800.95 |
| Cairo | Dawaya Nasr City | `PH-0105` | Heba Lotfy | 35 | 27,229.60 | 777.99 |
| Cairo | Dawaya Maadi | `PH-0104` | Karim Fathy | 23 | 22,247.00 | 967.26 |
| Mansoura | Dawaya Mansoura | `PH-0111` | Salma Abdelrahman | 28 | 20,551.00 | 733.96 |
| Cairo | Dawaya Heliopolis | `PH-0102` | Mohamed Saber | 20 | 18,545.60 | 927.28 |

```sql
SELECT b.city, b.branch_name, ph.pharmacist_code, ph.pharmacist_name,
       COUNT(DISTINCT s.sale_id)                                AS transaction_count,
       SUM(si.line_total)                                       AS total_revenue,
       ROUND(SUM(si.line_total) / COUNT(DISTINCT s.sale_id), 2) AS avg_transaction_value
FROM pharmacists ph
INNER JOIN branches b ON b.branch_id = ph.branch_id
INNER JOIN sales s ON s.pharmacist_id = ph.pharmacist_id
INNER JOIN sale_items si ON si.sale_id = s.sale_id
GROUP BY ph.pharmacist_id, b.branch_id
HAVING SUM(si.line_total) > 15000
ORDER BY total_revenue DESC;
```

> **Executive Insight:** Six pharmacists surpassed EGP 15,000—five across Cairo branches plus Salma Abdelrahman in Mansoura—led in total revenue by Amina Mansour (EGP 31,348.00) and Mostafa Ramadan (EGP 29,635.00). Karim Fathy (EGP 967.26 avg) and Mohamed Saber (EGP 927.28 avg) achieved the highest average basket values despite fewer checkouts, demonstrating consultative cross-selling habits worth scaling chain-wide.

---

### Part 3 — Multi-Table Commercial Intelligence

#### Q7. Top 10 Loyalty Customers by Total Spend

| Code | Customer Name | Phone | Visits | Total Spent (EGP) | Avg. Spend / Visit (EGP) |
| :--- | :--- | :--- | ---: | ---: | ---: |
| `CU-11720` | Tarek Lotfy | `01524275358` | 6 | 5,627.00 | 937.83 |
| `CU-22822` | Rania Soliman | `01266335522` | 2 | 5,464.00 | 2,732.00 |
| `CU-86297` | Mostafa Shalaby | `01536019223` | 5 | 5,464.00 | 1,092.80 |
| `CU-67871` | Aya Ibrahim | `01228558338` | 4 | 4,929.00 | 1,232.25 |
| `CU-62399` | Ali Farouk | `01090092637` | 5 | 4,870.00 | 974.00 |
| `CU-18160` | Hassan Mansour | `01249855208` | 7 | 4,835.00 | 690.71 |
| `CU-35481` | Salma Kamel | `01580124300` | 5 | 4,567.00 | 913.40 |
| `CU-51675` | Youssef Mahmoud | `01073908334` | 5 | 4,478.00 | 895.60 |
| `CU-23230` | Mariam Shalaby | `01551415367` | 4 | 4,344.00 | 1,086.00 |
| `CU-24862` | Mostafa Ragab | `01293144334` | 5 | 4,259.00 | 851.80 |

```sql
SELECT cu.customer_code, cu.customer_name, cu.customer_phone,
       COUNT(DISTINCT s.sale_id)                                AS visit_count,
       SUM(si.line_total)                                       AS total_spent,
       ROUND(SUM(si.line_total) / COUNT(DISTINCT s.sale_id), 2) AS avg_spend_per_visit
FROM customers cu
INNER JOIN sales s ON s.customer_id = cu.customer_id
INNER JOIN sale_items si ON si.sale_id = s.sale_id
GROUP BY cu.customer_id
ORDER BY total_spent DESC
LIMIT 10;
```

> **Executive Insight:** The top 10 loyalty customers spent EGP 48,837.00 combined (~22.6% of total chain revenue), led by Tarek Lotfy (EGP 5,627.00 over 6 visits) and most-frequent shopper Hassan Mansour (7 visits). Rania Soliman spent EGP 5,464.00 across just 2 visits (EGP 2,732.00 per visit), signaling strong upside from a tiered VIP retention program.

---

#### Q8. Itemized Receipt — Transaction `TXN-7009`

**Date:** `2026-07-02 15:01` · **Branch:** Dawaya Smouha · **Pharmacist:** Dina El-Gamal · **Customer:** Aya Farouk (`CU-91677`) · **Payment:** InstaPay · **Total:** **EGP 1,624.00**

| SKU | Product Name | Qty | Unit Price (EGP) | Line Total (EGP) |
| :--- | :--- | ---: | ---: | ---: |
| `SKU-1017` | Feroglobin 30 Caps | 1 | 236.00 | 236.00 |
| `SKU-1018` | Comtrex 20 Tabs | 2 | 52.00 | 104.00 |
| `SKU-1020` | Otrivin Adult Nasal Spray | 4 | 41.00 | 164.00 |
| `SKU-1027` | La Roche-Posay Anthelios SPF50 | 1 | 1,120.00 | 1,120.00 |

```sql
SELECT s.transaction_code, s.sale_date, b.branch_name, ph.pharmacist_name,
       COALESCE(cu.customer_name, 'Guest') AS customer_name, s.payment_method,
       p.product_sku, p.product_name, si.quantity_sold, si.unit_price_at_sale, si.line_total
FROM sales s
INNER JOIN branches b ON b.branch_id = s.branch_id
INNER JOIN pharmacists ph ON ph.pharmacist_id = s.pharmacist_id
LEFT JOIN customers cu ON cu.customer_id = s.customer_id
INNER JOIN sale_items si ON si.sale_id = s.sale_id
INNER JOIN products p ON p.product_id = si.product_id
WHERE s.transaction_code = 'TXN-7009'
ORDER BY si.sale_item_id ASC;
```

> **Executive Insight:** Receipt `TXN-7009` totaled EGP 1,624.00 across four products (8 units), with a single dermocosmetics item (La Roche-Posay Anthelios SPF50 at EGP 1,120.00) generating 69% of the basket value. Pairing Skin Care recommendations with routine Cold & Flu or supplement purchases represents a high-leverage basket expansion lever.

---

#### Q9. Dawaya Smouha Product Mix (`26` SKUs Sold · `90` Total Units · `EGP 21,505.00`)

*Category Summary at Dawaya Smouha (full 26-row SKU breakdown in `scripts/queries.sql`):*

| Category | Units Sold | Category Revenue (EGP) | Top SKU at Smouha (Units) |
| :--- | ---: | ---: | :--- |
| Cold & Flu | 19 | 990.00 | Otrivin Adult Nasal Spray (8), Comtrex 20 Tabs (6) |
| Cardiovascular | 14 | 1,602.00 | Concor 5mg 30 Tabs (6), Aspocid 75mg 30 Tabs (5) |
| Vitamins & Supplements | 12 | 4,755.00 | Centrum Adults 30 Tabs (5), Feroglobin 30 Caps (4) |
| Digestive Health | 10 | 1,944.00 | Nexium 40mg 14 Tabs (7) |
| Skin Care | 10 | 5,478.00 | Bepanthen Cream 30g (4), CeraVe Moisturising Cream (3) |
| Baby Care | 9 | 3,554.00 | Similac Gold 1 (5), Johnson's Baby Shampoo (3) |
| Diabetes | 7 | 2,176.00 | Glucophage 1000mg 30 Tabs (4) |
| Antibiotics | 5 | 790.00 | Zithromax 500mg 3 Tabs (5) |
| Pain Relief | 4 | 216.00 | Brufen 400mg 30 Tabs (4) |

```sql
SELECT c.category_name, p.product_sku, p.product_name,
       SUM(si.quantity_sold) AS total_quantity_sold,
       SUM(si.line_total)    AS total_revenue
FROM branches b
INNER JOIN sales s ON s.branch_id = b.branch_id
INNER JOIN sale_items si ON si.sale_id = s.sale_id
INNER JOIN products p ON p.product_id = si.product_id
INNER JOIN categories c ON c.category_id = p.category_id
WHERE b.branch_name = 'Dawaya Smouha'
GROUP BY c.category_id, p.product_id
ORDER BY c.category_name ASC, total_quantity_sold DESC, p.product_name ASC;
```

> **Executive Insight:** Dawaya Smouha sold 90 units (EGP 21,505.00) across 26 of Dawaya's 32 SKUs—Cold & Flu led in volume (19 units, EGP 990.00), while Skin Care (EGP 5,478.00) and Vitamins & Supplements (EGP 4,755.00) led in revenue. Six catalog items recorded zero sales—including high-turnover Pain Relief staples Panadol Extra and Cataflam—pointing to potential stockouts or local assortment gaps that merit an immediate inventory check.

---

#### Q10. Chain-Wide Branch & Pharmacist Revenue Coverage (Grouped by City)

| City | Branch Code | Branch Name | Pharmacist Code | Pharmacist Name | Total Revenue (EGP) |
| :--- | :--- | :--- | :--- | :--- | ---: |
| Alexandria | `BR-05` | Dawaya Smouha | `PH-0109` | Dina El-Gamal | 13,784.00 |
| Alexandria | `BR-05` | Dawaya Smouha | `PH-0110` | Youssef Hamdy | 7,721.00 |
| Cairo | `BR-01` | Dawaya Heliopolis | `PH-0101` | Amina Mansour | 31,348.00 |
| Cairo | `BR-01` | Dawaya Heliopolis | `PH-0102` | Mohamed Saber | 18,545.60 |
| Cairo | `BR-02` | Dawaya Maadi | `PH-0104` | Karim Fathy | 22,247.00 |
| Cairo | `BR-02` | Dawaya Maadi | `PH-0103` | Nourhan Adel | 13,229.00 |
| Cairo | `BR-03` | Dawaya Nasr City | `PH-0106` | Mostafa Ramadan | 29,635.00 |
| Cairo | `BR-03` | Dawaya Nasr City | `PH-0105` | Heba Lotfy | 27,229.60 |
| Giza | `BR-04` | Dawaya Dokki | `PH-0108` | Ahmed Zaki | 12,673.00 |
| Giza | `BR-04` | Dawaya Dokki | `PH-0107` | Rana Shawky | 9,289.40 |
| Mansoura | `BR-06` | Dawaya Mansoura | `PH-0111` | Salma Abdelrahman | 20,551.00 |
| Mansoura | `BR-06` | Dawaya Mansoura | `PH-0112` | Omar Khalil | 9,949.00 |
| New Administrative Capital | `BR-07` | Dawaya New Capital | `PH-0113` | Mai Hossam | **0.00** |

```sql
SELECT b.city, b.branch_code, b.branch_name, ph.pharmacist_code, ph.pharmacist_name,
       COALESCE(SUM(si.line_total), 0.00) AS total_revenue
FROM branches b
LEFT JOIN pharmacists ph ON ph.branch_id = b.branch_id
LEFT JOIN sales s ON s.pharmacist_id = ph.pharmacist_id
LEFT JOIN sale_items si ON si.sale_id = s.sale_id
GROUP BY b.branch_id, ph.pharmacist_id
ORDER BY b.city ASC, b.branch_name ASC, total_revenue DESC;
```

> **Executive Insight:** Cairo anchors two-thirds of chain revenue (EGP 142,234.20, or 65.8%, across Heliopolis, Maadi, and Nasr City), while pronounced revenue gaps between paired pharmacists at Heliopolis, Maadi, Smouha, and Mansoura point to shift-allocation imbalances or targeted coaching opportunities. Including newly opened Dawaya New Capital (`BR-07`) and Mai Hossam (`PH-0113`) at EGP 0.00 establishes a clean baseline for tracking launch ramp-up from day one.

---

## 6. Strategic Recommendations & Immediate Next Steps

1. **Audit the 5 Historical Till-Price Exceptions:** Finance should review the five single-row price overrides preserved in `sale_items` (`TXN-7226`, `TXN-7305`, `TXN-7313`, `TXN-7326`, `TXN-7463`—four of which show 90% decimal-shift discounts) and restrict manual till price overrides to manager-approved permissions in POS software.
2. **Accelerate Loyalty Conversion During Peak Shifts:** Launch a till-level loyalty sign-up prompt during afternoon and evening shifts at **Dawaya Nasr City**, where 73% of uncaptured Nasr City/Dokki cash guest checkouts occur, while introducing VIP retention offers for top-decile members contributing 22.6% of chain revenue.
3. **Scale High-Basket Cross-Selling Playbooks:** Pair consultative dermocosmetics and supplement recommendations—modeled on top average-basket pharmacists Karim Fathy (EGP 967.26) and Mohamed Saber (EGP 927.28)—with high-traffic Cold & Flu and Pain Relief visits.
4. **Resolve Assortment Gaps & Lift Underperforming Branches:** Audit Pain Relief inventory at **Dawaya Smouha** (zero Q3 sales on Panadol Extra and Cataflam) and deploy targeted local promotions to lift transaction volume at Smouha and Dokki above the 35-checkout benchmark.

---

## Appendix: PostgreSQL CLI Execution Verification

All three production SQL scripts (`scripts/schema.sql`, `scripts/seed.sql`, and `scripts/queries.sql`) were executed end-to-end via the `psql` command-line interface with `ON_ERROR_STOP=1`, confirming strict PostgreSQL compliance and zero execution errors.

### A.1 Schema Deployment (`scripts/schema.sql`)
![Schema Creation Successful Run](schema-successful-run.png)

### A.2 Legacy Data Migration & Row-Count Audit (`scripts/seed.sql`)
![Data Migration Successful Run](seed-successful-run.png)

### A.3 Analytical Query Execution (`scripts/queries.sql`)
![Analytical Queries Successful Run](queries-successful-run.png)
