# Dawaya Pharmacy — 3NF Database Normalization & Data Quality Governance

**Prepared for:** Tarek El-Sayed, VP of Operations — Dawaya Pharmacy  
**Scope:** Structural decomposition of legacy sales operations (`data/flat_sales_export.csv`, 1 July – 30 September 2026) into a Third Normal Form (3NF) PostgreSQL schema, alongside automated data-cleansing controls implemented in `scripts/schema.sql` and `scripts/seed.sql`.

---

## 1. Legacy Architecture Assessment (`0NF` Flat File)

Prior to modernization, daily branch operations were recorded in a single 17-column flat spreadsheet (573 rows in the Q3 2026 sample export):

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

### Operational Risks & Anomalies Identified
1. **Update Anomalies:** Modifying a product's list price, branch address, or staff name required manual edits across dozens of historical rows. Within the Q3 export alone, this caused:
   - Two inconsistent address spellings for `BR-01` (Dawaya Heliopolis: `12 El-Merghany St...` on 100 rows vs. `12 El Merghany Street...` on 23 rows).
   - Two name spellings for `PH-0102` (`Mohamed Saber` on 33 rows vs. `Mohammed Saber` on 7 rows).
   - Inconsistent product naming across four SKUs (`SKU-1001`, `SKU-1007`, `SKU-1010`, `SKU-1029`).
   - Direct exposure to billing discrepancies—mirroring the recent **EGP 180,000 billing error** caused by inconsistent price updates across spreadsheet rows.
2. **Insertion Anomalies:** New branches, pharmacists, products, or loyalty customers could not be registered without fabricating a sales transaction. Consequently, **Dawaya New Capital (`BR-07`)** and pharmacist **Mai Hossam (`PH-0113`)**, which opened on 1 October 2026, could not exist in the flat sales register prior to their first checkout.
3. **Deletion Anomalies:** Voiding or deleting a checkout row risked permanently erasing the sole record of a loyalty customer, pharmacist, or product.
4. **Derived-Data & Duplication Errors:** Manual entry of `total_line_price` produced four arithmetic errors (`TXN-7079`, `TXN-7265`, `TXN-7301`, `TXN-7440`), and manual copy-pasting introduced two exact duplicate rows (`TXN-7199`/`SKU-1009` and `TXN-7426`/`SKU-1032`).

---

## 2. Step-by-Step Normalization to Third Normal Form (3NF)

### First Normal Form (1NF) — Atomicity & Deduplication
- **Eliminate duplicate records:** Exact double-pasted rows (`TXN-7199`/`SKU-1009` and `TXN-7426`/`SKU-1032`) are removed, consolidating 573 raw rows into **571 unique line items** across **281 transactions**.
- **Enforce atomic columns:** Composite `branch_address` values are decomposed into atomic `street_address` and `city` fields, enabling clean regional analysis across Cairo, Giza, Alexandria, Mansoura, and the New Administrative Capital without fragile string parsing.
- **Standardize field formats:** All 95 loyalty customer phone numbers are normalized from mixed formats (`+20 1X XXXX XXXX` and `01XXXXXXXXX`) into a single canonical 11-digit Egyptian mobile format (`01XXXXXXXXX`).
- **Define the composite candidate key:** `(transaction_id, product_id)` uniquely identifies each line item in the flat relation.

### Second Normal Form (2NF) — Removal of Partial Dependencies
In the 1NF relation keyed by `(transaction_id, product_id)`, non-key attributes depend on only part of the composite key:
- **Dependent solely on `transaction_id`:** `transaction_date`, branch attributes, pharmacist attributes, customer attributes, and `payment_method`.
- **Dependent solely on `product_id`:** `product_name`, `category_name`, and current catalog `unit_price`.
- **Dependent on the full composite key `(transaction_id, product_id)`:** `unit_price_at_sale` and `quantity_sold`.

Decomposing these partial dependencies yields three core relations: **`sales`** (checkout header), **`products`** (master catalog), and **`sale_items`** (line-item junction table).

### Third Normal Form (3NF) — Removal of Transitive & Derived Dependencies
Four transitive and derived dependencies are then resolved:
1. **Product categories (`product_id -> category_name`):** Extracted into a dedicated **`categories`** lookup table referenced via `products.category_id`.
2. **Branch, pharmacist, and customer master data (`transaction_id -> entity_id -> attributes`):** Extracted into independent **`branches`**, **`pharmacists`**, and **`customers`** master tables referenced via foreign keys from `sales`.
3. **Architectural separation of `sales.branch_id` and `pharmacists.branch_id`:**
   - `pharmacists.branch_id` records each pharmacist's assigned home branch, ensuring newly onboarded branches and staff with zero sales (`BR-07` / `PH-0113`) are fully represented in operational reporting.
   - `sales.branch_id` is intentionally retained on `sales` to record the exact physical branch where a checkout took place—protecting historical branch revenue attribution if a pharmacist transfers or covers shifts at another branch.
4. **Derived line totals (`{unit_price_at_sale, quantity_sold} -> total_line_price`):** Manual CSV totals are discarded. Instead, `sale_items.line_total` is implemented as a PostgreSQL generated column (`NUMERIC(10, 2) GENERATED ALWAYS AS (unit_price_at_sale * quantity_sold) STORED`), guaranteeing permanent arithmetic accuracy without update anomalies.

---

## 3. Target 3NF Schema Overview (7 Tables)

All seven tables implement **`SERIAL` surrogate primary keys** alongside **`UNIQUE NOT NULL` natural business codes** (`branch_code`, `pharmacist_code`, `customer_code`, `product_sku`, `transaction_code`) to ensure stable internal joins while preserving Dawaya's operational identifiers.

| Table | Primary Key | Natural Unique Key | Foreign Keys | Cardinality Role |
| :--- | :--- | :--- | :--- | :--- |
| `branches` | `branch_id` (`SERIAL`) | `branch_code` | — | `1:N` to `pharmacists`; `1:N` to `sales` |
| `pharmacists` | `pharmacist_id` (`SERIAL`) | `pharmacist_code` | `branch_id -> branches` | `N:1` to `branches`; `1:N` to `sales` |
| `customers` | `customer_id` (`SERIAL`) | `customer_code` | — | `0..1:N` to `sales` (nullable FK for walk-in guests) |
| `categories` | `category_id` (`SERIAL`) | `category_name` | — | `1:N` to `products` |
| `products` | `product_id` (`SERIAL`) | `product_sku` | `category_id -> categories` | `N:1` to `categories`; `1:N` to `sale_items` |
| `sales` | `sale_id` (`SERIAL`) | `transaction_code` | `branch_id`, `pharmacist_id`, `customer_id` (NULL) | Checkout header; `1:N` to `sale_items` |
| `sale_items` | `sale_item_id` (`SERIAL`) | `(sale_id, product_id)` | `sale_id -> sales`, `product_id -> products` | Resolves `M:N` relationship between `sales` and `products` |

### Payment Channel Constraint Rationale
Dawaya currently supports three fixed payment channels (`Cash`, `Card`, `InstaPay`) with no payment-level metadata (such as gateway fees or settlement windows). Enforcing `CHECK (payment_method IN ('Cash', 'Card', 'InstaPay'))` on `sales` guarantees strict domain integrity while keeping queries lean and aligned with the seven core business entities. Should Dawaya introduce payment-processor metadata in the future, this column can seamlessly expand into a lookup table.

---

## 4. Data Quality Audit & Remediation Controls

Every legacy data issue documented in `docs/data_dictionary.md` is systematically resolved by the database schema (`scripts/schema.sql`) and automated migration pipeline (`scripts/seed.sql`):

| Legacy Data Issue | Audit Findings in Q3 Export | Automated Remediation & Preventive Control |
| :--- | :--- | :--- |
| **Inconsistent spellings** (branch, pharmacist, product) | • `BR-01`: 2 address variants (100 vs. 23 rows)<br>• `PH-0102`: `Mohamed Saber` (33) vs. `Mohammed Saber` (7)<br>• 4 SKUs (`SKU-1001`, `SKU-1007`, `SKU-1010`, `SKU-1029`) had shortened or alternate names | `seed.sql` maps every record to its canonical full label keyed by its stable business code (`BR-*`, `PH-*`, `SKU-*`) prior to master-table loading. Master tables eliminate future free-text drift. |
| **Mixed phone number formats** | 45 of 95 loyalty customers appeared with both `01XXXXXXXXX` (381 rows) and `+20 1X XXXX XXXX` (68 rows). | `seed.sql` strips punctuation/spaces and converts leading `20` to `0` into canonical `01XXXXXXXXX`. `schema.sql` enforces `UNIQUE` and `CHECK (customer_phone ~ '^01[0125][0-9]{8}$')`. |
| **Official price updates vs. till overrides** | • **5 official list price increases on 15 Aug 2026:** `SKU-1004` (172→188), `SKU-1008` (312→336), `SKU-1012` (925→990), `SKU-1014` (610→655), `SKU-1029` (455→489).<br>• **5 single-row manual till overrides/typos:** `TXN-7226`/`SKU-1021` (94.60 vs. 86.00), `TXN-7305`/`SKU-1013` (54.00 vs. 540.00), `TXN-7313`/`SKU-1006` (6.40 vs. 64.00), `TXN-7326`/`SKU-1017` (23.60 vs. 236.00), `TXN-7463`/`SKU-1015` (34.50 vs. 345.00). | • **`products.unit_price`** dynamically loads the **current official catalog price** (latest recurring price per SKU), capturing all 15 Aug updates while excluding one-off till overrides.<br>• **`sale_items.unit_price_at_sale`** preserves the **exact historical price billed at checkout** to maintain a faithful accounting audit trail and allow finance to reconcile till exceptions against catalog pricing. |
| **Manual line-total arithmetic errors** | 4 rows failed `unit_price * quantity_sold = total_line_price` (`TXN-7079`: 34 vs. 54; `TXN-7265`: 1,270 vs. 1,220; `TXN-7301`: 366 vs. 316; `TXN-7440`: 469 vs. 489). | Raw spreadsheet totals are discarded; `sale_items.line_total` is computed automatically via PostgreSQL `GENERATED ALWAYS AS (unit_price_at_sale * quantity_sold) STORED`, guaranteeing 100% accuracy. |
| **Duplicate pasted rows** | 2 exact duplicate entries (`TXN-7199`/`SKU-1009` and `TXN-7426`/`SKU-1032`). | `seed.sql` deduplicates via `SELECT DISTINCT`, and `schema.sql` enforces `UNIQUE (sale_id, product_id)` to prevent duplicate line items in future checkouts. |
| **New branch onboarding (zero sales)** | `BR-07` (Dawaya New Capital) and `PH-0113` (Mai Hossam) opened 1 October 2026 and were absent from Q3 sales data. | Inserted directly into `branches` and `pharmacists` during migration, demonstrating full resolution of the legacy insertion anomaly. |
