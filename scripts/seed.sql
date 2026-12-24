-- =============================================================================
-- Dawaya Pharmacy — Legacy Data Migration & Cleaning Script (PostgreSQL / psql)
-- =============================================================================
-- Purpose:
--   Loads raw Q3 2026 transactional data from data/flat_sales_export.csv into
--   a temporary staging table via psql's client-side \copy command, applies
--   documented data-cleaning rules, populates the 7 normalized 3NF tables
--   defined in scripts/schema.sql, and inserts post-Q3 reference records
--   (BR-07 Dawaya New Capital and PH-0113 Mai Hossam).
--
-- Execution (run from the project root directory):
--   psql -U postgres -d dawaya -v ON_ERROR_STOP=1 -f scripts/seed.sql
--
-- Technical Notes:
--   - Uses psql's \copy (client-side) with a cross-platform relative path
--     ('data/flat_sales_export.csv') so the script runs portably on any machine
--     without server filesystem privileges or hardcoded absolute paths.
--   - Executes atomically within a single BEGIN ... COMMIT transaction.
-- =============================================================================

BEGIN;

-- Reset target tables in safe reverse-FK order so the migration is idempotent
TRUNCATE TABLE sale_items, sales, products, categories, customers, pharmacists, branches
RESTART IDENTITY CASCADE;

-- -----------------------------------------------------------------------------
-- STEP 1: Stage raw legacy flat-file export (573 rows) via psql \copy
-- -----------------------------------------------------------------------------
CREATE TEMP TABLE staging_flat_sales (
    transaction_id   VARCHAR(15)    NOT NULL,
    transaction_date TIMESTAMP      NOT NULL,
    branch_id        VARCHAR(10)    NOT NULL,
    branch_name      VARCHAR(100)   NOT NULL,
    branch_address   VARCHAR(200)   NOT NULL,
    pharmacist_id    VARCHAR(10)    NOT NULL,
    pharmacist_name  VARCHAR(100)   NOT NULL,
    customer_id      VARCHAR(15)    NULL,
    customer_name    VARCHAR(100)   NULL,
    customer_phone   VARCHAR(30)    NULL,
    payment_method   VARCHAR(20)    NOT NULL,
    product_id       VARCHAR(15)    NOT NULL,
    product_name     VARCHAR(150)   NOT NULL,
    category_name    VARCHAR(60)    NOT NULL,
    unit_price       NUMERIC(10, 2) NOT NULL,
    quantity_sold    INTEGER        NOT NULL,
    total_line_price NUMERIC(10, 2) NOT NULL
) ON COMMIT DROP;

\copy staging_flat_sales FROM 'data/flat_sales_export.csv' WITH (FORMAT csv, HEADER true, NULL '', ENCODING 'UTF8')

-- -----------------------------------------------------------------------------
-- STEP 2: Clean spelling and formatting inconsistencies in staging
-- -----------------------------------------------------------------------------

-- 2a. Standardize BR-01 address ('12 El Merghany Street...' -> '12 El-Merghany St...')
UPDATE staging_flat_sales
SET branch_address = '12 El-Merghany St, Heliopolis, Cairo'
WHERE branch_id = 'BR-01';

-- 2b. Standardize PH-0102 pharmacist name ('Mohammed Saber' -> 'Mohamed Saber')
UPDATE staging_flat_sales
SET pharmacist_name = 'Mohamed Saber'
WHERE pharmacist_id = 'PH-0102';

-- 2c. Standardize inconsistent product names on 4 SKUs to their canonical labels
UPDATE staging_flat_sales
SET product_name = 'Panadol Extra 24 Tabs'
WHERE product_id = 'SKU-1001';

UPDATE staging_flat_sales
SET product_name = 'Concor 5mg 30 Tabs'
WHERE product_id = 'SKU-1007';

UPDATE staging_flat_sales
SET product_name = 'Glucophage 1000mg 30 Tabs'
WHERE product_id = 'SKU-1010';

UPDATE staging_flat_sales
SET product_name = 'Pampers Size 4 (52 pcs)'
WHERE product_id = 'SKU-1029';

-- 2d. Normalize all Egyptian mobile numbers into canonical 11-digit format (01XXXXXXXXX)
--     Strips '+' and spaces, then replaces leading country code '20' with '0'.
UPDATE staging_flat_sales
SET customer_phone = CASE
    WHEN REGEXP_REPLACE(customer_phone, '[^0-9]', '', 'g') LIKE '20%'
         AND LENGTH(REGEXP_REPLACE(customer_phone, '[^0-9]', '', 'g')) = 12
        THEN '0' || SUBSTRING(REGEXP_REPLACE(customer_phone, '[^0-9]', '', 'g') FROM 3)
    ELSE REGEXP_REPLACE(customer_phone, '[^0-9]', '', 'g')
END
WHERE customer_phone IS NOT NULL;

-- -----------------------------------------------------------------------------
-- STEP 3: Populate normalized 3NF tables in foreign-key dependency order
-- -----------------------------------------------------------------------------

-- 3a. Branches (6 active Q3 branches decomposed into atomic street_address & city)
INSERT INTO branches (branch_code, branch_name, street_address, city)
SELECT DISTINCT
    branch_id,
    branch_name,
    TRIM(REGEXP_REPLACE(branch_address, ',[^,]+$', '')),
    TRIM(SUBSTRING(branch_address FROM '[^,]+$'))
FROM staging_flat_sales
ORDER BY branch_id;

-- Add reference branch opened 1 October 2026 (zero Q3 sales)
INSERT INTO branches (branch_code, branch_name, street_address, city)
VALUES ('BR-07', 'Dawaya New Capital', 'Downtown Mall, R7', 'New Administrative Capital');

-- 3b. Pharmacists (12 Q3 pharmacists linked to their assigned home branch)
INSERT INTO pharmacists (pharmacist_code, pharmacist_name, branch_id)
SELECT DISTINCT
    st.pharmacist_id,
    st.pharmacist_name,
    b.branch_id
FROM staging_flat_sales st
INNER JOIN branches b
    ON b.branch_code = st.branch_id
ORDER BY st.pharmacist_id;

-- Add reference pharmacist assigned to BR-07 (zero Q3 sales)
INSERT INTO pharmacists (pharmacist_code, pharmacist_name, branch_id)
SELECT 'PH-0113', 'Mai Hossam', b.branch_id
FROM branches b
WHERE b.branch_code = 'BR-07';

-- 3c. Loyalty Customers (95 unique loyalty members; walk-in guests excluded)
INSERT INTO customers (customer_code, customer_name, customer_phone)
SELECT DISTINCT
    customer_id,
    customer_name,
    customer_phone
FROM staging_flat_sales
WHERE customer_id IS NOT NULL
ORDER BY customer_id;

-- 3d. Product Categories (9 distinct categories)
INSERT INTO categories (category_name)
SELECT DISTINCT category_name
FROM staging_flat_sales
ORDER BY category_name;

-- 3e. Products (32 unique SKUs)
--     Derives the current official catalog price per SKU as the latest price
--     appearing more than once, capturing all five 15 Aug 2026 price revisions
--     while excluding the five single-row manual till overrides/typos.
INSERT INTO products (product_sku, product_name, category_id, unit_price)
SELECT
    p_src.product_id,
    p_src.product_name,
    c.category_id,
    (
        SELECT s1.unit_price
        FROM staging_flat_sales s1
        WHERE s1.product_id = p_src.product_id
        GROUP BY s1.unit_price
        HAVING COUNT(*) > 1
        ORDER BY MAX(s1.transaction_date) DESC
        LIMIT 1
    ) AS current_unit_price
FROM (
    SELECT DISTINCT product_id, product_name, category_name
    FROM staging_flat_sales
) AS p_src
INNER JOIN categories c
    ON c.category_name = p_src.category_name
ORDER BY p_src.product_id;

-- 3f. Sales (281 unique checkout headers; LEFT JOIN keeps customer_id NULL for guests)
INSERT INTO sales (transaction_code, sale_date, branch_id, pharmacist_id, customer_id, payment_method)
SELECT DISTINCT
    st.transaction_id,
    st.transaction_date,
    b.branch_id,
    ph.pharmacist_id,
    cu.customer_id,
    st.payment_method
FROM staging_flat_sales st
INNER JOIN branches b
    ON b.branch_code = st.branch_id
INNER JOIN pharmacists ph
    ON ph.pharmacist_code = st.pharmacist_id
LEFT JOIN customers cu
    ON cu.customer_code = st.customer_id
ORDER BY st.transaction_id;

-- 3g. Sale Items (571 unique line items)
--     - SELECT DISTINCT removes the 2 exact double-pasted lines (TXN-7199/SKU-1009, TXN-7426/SKU-1032).
--     - unit_price_at_sale preserves the exact historical price charged at checkout.
--     - line_total is computed automatically via PostgreSQL GENERATED ALWAYS AS,
--       correcting all 4 manual arithmetic errors present in the legacy export.
INSERT INTO sale_items (sale_id, product_id, unit_price_at_sale, quantity_sold)
SELECT DISTINCT
    s.sale_id,
    p.product_id,
    st.unit_price,
    st.quantity_sold
FROM staging_flat_sales st
INNER JOIN sales s
    ON s.transaction_code = st.transaction_id
INNER JOIN products p
    ON p.product_sku = st.product_id
ORDER BY s.sale_id, p.product_id;

COMMIT;

-- -----------------------------------------------------------------------------
-- STEP 4: Post-Migration Row Count Verification
-- -----------------------------------------------------------------------------
SELECT 'branches'    AS table_name, COUNT(*) AS row_count FROM branches
UNION ALL
SELECT 'pharmacists' AS table_name, COUNT(*) AS row_count FROM pharmacists
UNION ALL
SELECT 'customers'   AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL
SELECT 'categories'  AS table_name, COUNT(*) AS row_count FROM categories
UNION ALL
SELECT 'products'    AS table_name, COUNT(*) AS row_count FROM products
UNION ALL
SELECT 'sales'       AS table_name, COUNT(*) AS row_count FROM sales
UNION ALL
SELECT 'sale_items'  AS table_name, COUNT(*) AS row_count FROM sale_items;
