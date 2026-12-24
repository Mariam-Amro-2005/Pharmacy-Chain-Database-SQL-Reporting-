# Dawaya Pharmacy — Database Normalization (3NF) & Data Cleaning Design

This document completes **Task 3** of the engagement (`Database Normalization and Design Principles`) and details the cleaning decisions required by `data_dictionary.md`. It is structured so you can include it directly in the final executive PDF report (`Dawaya_Database_Architecture_and_Insights.pdf`).

---

## 1. Starting Point: Unnormalized Flat File (`0NF` / Flat Export)

The legacy flat export (`data/flat_sales_export.csv`, 573 rows covering 1 July – 30 September 2026) stores every business concept in a single 17-column spreadsheet:

```text
flat_sales_export(
    transaction_id, transaction_date,
    branch_id, branch_name, branch_address,
    pharmacist_id, pharmacist_name,
    customer_id, customer_name, customer_phone,
    payment_method,
    product_id, product_name, category_name,
    unit_price, quantity_sold, total_line_price
)
```

### Observed Anomalies in the Legacy Spreadsheet
1. **Update Anomalies**: Updating a single product's list price, a branch's address, or a pharmacist's name requires editing dozens of historical rows. In the export, this already caused:
   - `BR-01` (Dawaya Heliopolis) to appear with two different address strings (`12 El-Merghany St...` on 100 rows vs. `12 El Merghany Street...` on 23 rows).
   - `PH-0102` to appear as both `Mohamed Saber` (33 rows) and `Mohammed Saber` (7 rows).
   - Four SKUs (`SKU-1001`, `SKU-1007`, `SKU-1010`, `SKU-1029`) to appear under inconsistent names.
   - Directly analogous to the **EGP 180,000 billing error**, updating `unit_price` in a flat sheet risks either corrupting historical revenue or leaving stale prices on active rows.
2. **Insertion Anomalies**: Dawaya cannot record a new branch, pharmacist, product, or loyalty customer without fabricating a fake sale. For example, **Dawaya New Capital (`BR-07`)** and its pharmacist **Mai Hossam (`PH-0113`)** opened on 1 October 2026 and could not exist in the flat sales export because they had zero sales during Q3 2026.
3. **Deletion Anomalies**: Deleting a transaction row (for instance, voiding a cancelled order) can permanently erase the only record of a customer, product, or pharmacist.
4. **Derived-Data & Duplication Anomalies**: Because `total_line_price` is typed manually instead of computed, 4 rows contain arithmetic errors (`TXN-7079`, `TXN-7265`, `TXN-7301`, `TXN-7440`), and 2 rows were accidentally pasted twice (`TXN-7199`/`SKU-1009` and `TXN-7426`/`SKU-1032`).

---

## 2. Step-by-Step Normalization to Third Normal Form (3NF)

### Step 1 — First Normal Form (1NF): Atomicity & Primary Key
To satisfy **1NF**, every column must hold atomic (indivisible) values, duplicate rows must be eliminated, and each record must have a well-defined primary key:
- **Remove duplicate rows**: Deduplicate the 2 exact double-pasted lines (`TXN-7199`/`SKU-1009` and `TXN-7426`/`SKU-1032`), reducing 573 raw rows to **571 unique line items** across **281 transactions**.
- **Enforce atomic columns**: Split composite `branch_address` into atomic `street_address` and `city` attributes so regional queries (Cairo, Giza, Alexandria, Mansoura, New Administrative Capital) do not require string parsing.
- **Standardize formats**: Normalize all 95 Egyptian mobile numbers from mixed formats (`+20 1X XXXX XXXX` and `01XXXXXXXXX`) into one atomic canonical format (`01XXXXXXXXX`).
- **Identify the composite candidate key** of the flat table: `(transaction_id, product_id)`.

### Step 2 — Second Normal Form (2NF): Remove Partial Dependencies
In the 1NF table with composite key `(transaction_id, product_id)`, non-key attributes depend on only *part* of the key:
- Attributes depending only on `transaction_id`:
  - `transaction_id -> transaction_date, branch_id, branch_name, street_address, city, pharmacist_id, pharmacist_name, customer_id, customer_name, customer_phone, payment_method`
- Attributes depending only on `product_id`:
  - `product_id -> product_name, category_name, current_unit_price`
- Attributes depending on the **full** composite key `(transaction_id, product_id)`:
  - `(transaction_id, product_id) -> unit_price_at_sale, quantity_sold`

Decomposing removes all partial dependencies into three relations:
1. **`sales`** (transaction header)
2. **`products`** (product catalog)
3. **`sale_items`** (line items joining `sales` and `products`)

### Step 3 — Third Normal Form (3NF): Remove Transitive & Derived Dependencies
Examining the 2NF tables reveals four remaining transitive/derived dependencies:
1. Inside `products`: `product_id -> category_name` repeats category labels across multiple SKUs.
   - **Resolution**: Extract **`categories`** (`category_id`, `category_name`) and reference `category_id` from `products`.
2. Inside `sales`:
   - `transaction_id -> branch_id -> {branch_name, street_address, city}`
   - `transaction_id -> pharmacist_id -> {pharmacist_name, home branch_id}`
   - `transaction_id -> customer_id -> {customer_name, customer_phone}`
   - **Resolution**: Extract **`branches`**, **`pharmacists`**, and **`customers`** as independent master tables referenced via foreign keys from `sales`.
3. **Design Note on `sales.branch_id` vs. `pharmacists.branch_id`**:
   - Each pharmacist is assigned a home branch (`pharmacists.branch_id`), which is required so branches and pharmacists with zero sales (like `BR-07` / `PH-0113`) are still linked.
   - `sales.branch_id` is intentionally retained on `sales` to record *the branch where the transaction physically occurred*—protecting historical branch revenue if a pharmacist later transfers or covers a shift at another branch.
4. Inside `sale_items`: `total_line_price` is functionally determined by `{unit_price_at_sale, quantity_sold}` (a derived/transitive dependency).
   - **Resolution**: Do **not** store manually entered totals. Instead, define `line_total` as a PostgreSQL generated column: `NUMERIC(10,2) GENERATED ALWAYS AS (unit_price_at_sale * quantity_sold) STORED`. PostgreSQL guarantees `line_total` is always mathematically exact and eliminates update anomalies.

---

## 3. Resulting 3NF Relational Schema (7 Tables)

All 7 tables use **`SERIAL` surrogate primary keys** (per PostgreSQL best practices and engagement DDL requirements) alongside **`UNIQUE NOT NULL` natural business codes** (`branch_code`, `pharmacist_code`, `customer_code`, `product_sku`, `transaction_code`) to preserve legacy identifiers cleanly.

| Table | Primary Key | Natural Business Key | Foreign Keys | Cardinality Role |
| :--- | :--- | :--- | :--- | :--- |
| `branches` | `branch_id` (SERIAL) | `branch_code` (UNIQUE) | — | 1:N to `pharmacists`, 1:N to `sales` |
| `pharmacists` | `pharmacist_id` (SERIAL) | `pharmacist_code` (UNIQUE) | `branch_id -> branches` | N:1 to `branches`, 1:N to `sales` |
| `customers` | `customer_id` (SERIAL) | `customer_code` (UNIQUE) | — | 0..1:N to `sales` (nullable FK for guests) |
| `categories` | `category_id` (SERIAL) | `category_name` (UNIQUE) | — | 1:N to `products` |
| `products` | `product_id` (SERIAL) | `product_sku` (UNIQUE) | `category_id -> categories` | N:1 to `categories`, 1:N to `sale_items` |
| `sales` | `sale_id` (SERIAL) | `transaction_code` (UNIQUE) | `branch_id`, `pharmacist_id`, `customer_id` (NULL) | Resolves checkout header; 1:N to `sale_items` |
| `sale_items` | `sale_item_id` (SERIAL) | `(sale_id, product_id)` (UNIQUE) | `sale_id -> sales`, `product_id -> products` | Resolves M:N between `sales` and `products` |

### Why `payment_method` Uses a `CHECK` Constraint
Only 3 fixed payment methods exist (`Cash`, `Card`, `InstaPay`) with no additional attributes. Enforcing `CHECK (payment_method IN ('Cash', 'Card', 'InstaPay'))` on `sales` guarantees domain integrity while keeping the schema aligned with the 7 core entities and avoiding unnecessary joins. If Dawaya later tracks payment-processor fees or settlement rules, `payment_method` can be promoted to a `payment_methods` lookup table.

---

## 4. How the Design & Migration Script Resolve Every Known Data Problem

| Known Problem (`data_dictionary.md`) | Exact Findings in `flat_sales_export.csv` | Resolution in Schema & `seed.sql` |
| :--- | :--- | :--- |
| **1. Inconsistent spellings** (branch, pharmacist, product) | • `BR-01`: 2 address spellings (100 vs. 23 rows)<br>• `PH-0102`: `Mohamed Saber` (33) vs. `Mohammed Saber` (7)<br>• 4 SKUs had short/alternate names (`SKU-1001`, `SKU-1007`, `SKU-1010`, `SKU-1029`) | `seed.sql` standardizes each entity to its canonical full name/address keyed by its reliable code (`BR-01`, `PH-0102`, `SKU-*`) before loading master tables. Moving forward, staff select IDs rather than re-typing text. |
| **2. Mixed phone number formats** | 45 of 95 loyalty customers appeared with both `01XXXXXXXXX` (381 rows) and `+20 1X XXXX XXXX` (68 rows). | `seed.sql` strips non-digits and converts leading `20` to `0`, producing one canonical `01XXXXXXXXX` number per customer. `schema.sql` enforces `UNIQUE` and `CHECK (customer_phone ~ '^01[0125][0-9]{8}$')`. |
| **3. Price updates & till overrides** | • **5 official list price increases on 15 Aug 2026**: `SKU-1004` (172→188), `SKU-1008` (312→336), `SKU-1012` (925→990), `SKU-1014` (610→655), `SKU-1029` (455→489).<br>• **5 single-row till overrides/typos**: `TXN-7226`/`SKU-1021` (94.60 vs. 86.00), `TXN-7305`/`SKU-1013` (54.00 vs. 540.00), `TXN-7313`/`SKU-1006` (6.40 vs. 64.00), `TXN-7326`/`SKU-1017` (23.60 vs. 236.00), `TXN-7463`/`SKU-1015` (34.50 vs. 345.00). | • **`products.unit_price`** stores the **current official catalog price** (post-15 Aug 2026), explicitly excluding the 5 one-off till overrides.<br>• **`sale_items.unit_price_at_sale`** preserves the **actual historical price charged at the till** for accounting auditability, allowing finance to audit discrepancies against `products.unit_price` without rewriting historical receipts. |
| **4. Mistyped `total_line_price`** | 4 rows had arithmetic errors (`TXN-7079`: 34 vs. 54; `TXN-7265`: 1270 vs. 1220; `TXN-7301`: 366 vs. 316; `TXN-7440`: 469 vs. 489). | Manual totals from the CSV are discarded; `sale_items.line_total` is computed automatically via `GENERATED ALWAYS AS (unit_price_at_sale * quantity_sold) STORED`, guaranteeing 100% arithmetic accuracy. |
| **5. Duplicate pasted lines** | 2 exact duplicate rows: `TXN-7199`/`SKU-1009` and `TXN-7426`/`SKU-1032`. | `seed.sql` deduplicates identical rows using `SELECT DISTINCT`, and `schema.sql` enforces `UNIQUE (sale_id, product_id)` on `sale_items` to prevent future double-entry. |
| **6. New branch with zero sales** | `BR-07` (`Dawaya New Capital`) and `PH-0113` (`Mai Hossam`) opened 1 Oct 2026 and are absent from the Q3 CSV. | Inserted directly into `branches` and `pharmacists` in `seed.sql`—demonstrating that 3NF eliminates the legacy insertion anomaly. |
