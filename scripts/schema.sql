-- =============================================================================
-- Dawaya Pharmacy — Physical Database Schema (PostgreSQL 3NF DDL)
-- Task 4: Schema Definition and Table Management
-- =============================================================================
-- Target RDBMS : PostgreSQL (tested on PostgreSQL 18.2)
-- Normalization: Third Normal Form (3NF)
-- Entities     : branches, pharmacists, customers, categories, products,
--                sales, sale_items
-- =============================================================================

-- Clean reset for idempotent re-execution during development/testing
DROP TABLE IF EXISTS sale_items CASCADE;
DROP TABLE IF EXISTS sales CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS categories CASCADE;
DROP TABLE IF EXISTS customers CASCADE;
DROP TABLE IF EXISTS pharmacists CASCADE;
DROP TABLE IF EXISTS branches CASCADE;

-- -----------------------------------------------------------------------------
-- 1. branches
--    Master table of Dawaya Pharmacy branches.
--    Address is decomposed into atomic street_address and city columns (1NF).
-- -----------------------------------------------------------------------------
CREATE TABLE branches (
    branch_id      SERIAL       PRIMARY KEY,
    branch_code    VARCHAR(10)  NOT NULL UNIQUE,
    branch_name    VARCHAR(100) NOT NULL UNIQUE,
    street_address VARCHAR(150) NOT NULL,
    city           VARCHAR(60)  NOT NULL
);

-- -----------------------------------------------------------------------------
-- 2. pharmacists
--    Master table of licensed pharmacists, each assigned to a home branch.
--    Linking pharmacists directly to branches resolves the insertion anomaly
--    for new branches/pharmacists with zero sales (e.g., BR-07 / PH-0113).
-- -----------------------------------------------------------------------------
CREATE TABLE pharmacists (
    pharmacist_id   SERIAL       PRIMARY KEY,
    pharmacist_code VARCHAR(10)  NOT NULL UNIQUE,
    pharmacist_name VARCHAR(100) NOT NULL,
    branch_id       INTEGER      NOT NULL,
    CONSTRAINT fk_pharmacists_branch
        FOREIGN KEY (branch_id)
        REFERENCES branches (branch_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- -----------------------------------------------------------------------------
-- 3. customers
--    Loyalty program customers. Walk-in guest checkouts are represented by
--    NULL customer_id in sales rather than dummy rows in this table.
--    Egyptian mobile numbers are standardized to 11 digits (01XXXXXXXXX).
-- -----------------------------------------------------------------------------
CREATE TABLE customers (
    customer_id    SERIAL       PRIMARY KEY,
    customer_code  VARCHAR(15)  NOT NULL UNIQUE,
    customer_name  VARCHAR(100) NOT NULL,
    customer_phone VARCHAR(15)  NOT NULL UNIQUE,
    CONSTRAINT chk_customers_phone_format
        CHECK (customer_phone ~ '^01[0125][0-9]{8}$')
);

-- -----------------------------------------------------------------------------
-- 4. categories
--    Lookup table of product categories (eliminates transitive category names).
-- -----------------------------------------------------------------------------
CREATE TABLE categories (
    category_id   SERIAL      PRIMARY KEY,
    category_name VARCHAR(60) NOT NULL UNIQUE
);

-- -----------------------------------------------------------------------------
-- 5. products
--    Product catalog holding the current official list price (unit_price).
--    Updating unit_price here never mutates historical sales receipts.
-- -----------------------------------------------------------------------------
CREATE TABLE products (
    product_id   SERIAL         PRIMARY KEY,
    product_sku  VARCHAR(15)    NOT NULL UNIQUE,
    product_name VARCHAR(150)   NOT NULL,
    category_id  INTEGER        NOT NULL,
    unit_price   NUMERIC(10, 2) NOT NULL,
    CONSTRAINT fk_products_category
        FOREIGN KEY (category_id)
        REFERENCES categories (category_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_products_unit_price_positive
        CHECK (unit_price > 0)
);

-- -----------------------------------------------------------------------------
-- 6. sales
--    Header table for checkout transactions.
--    - customer_id is nullable to support walk-in guest checkouts.
--    - branch_id records the exact branch where the sale occurred (preserving
--      historical branch revenue even if a pharmacist later transfers).
--    - payment_method is constrained to the three supported payment channels.
-- -----------------------------------------------------------------------------
CREATE TABLE sales (
    sale_id          SERIAL      PRIMARY KEY,
    transaction_code VARCHAR(15) NOT NULL UNIQUE,
    sale_date        TIMESTAMP   NOT NULL,
    branch_id        INTEGER     NOT NULL,
    pharmacist_id    INTEGER     NOT NULL,
    customer_id      INTEGER     NULL,
    payment_method   VARCHAR(20) NOT NULL,
    CONSTRAINT fk_sales_branch
        FOREIGN KEY (branch_id)
        REFERENCES branches (branch_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_sales_pharmacist
        FOREIGN KEY (pharmacist_id)
        REFERENCES pharmacists (pharmacist_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_sales_customer
        FOREIGN KEY (customer_id)
        REFERENCES customers (customer_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_sales_payment_method
        CHECK (payment_method IN ('Cash', 'Card', 'InstaPay'))
);

-- -----------------------------------------------------------------------------
-- 7. sale_items
--    Associative (junction) table resolving the M:N relationship between
--    sales and products.
--    - unit_price_at_sale freezes the exact price charged at checkout.
--    - line_total is a PostgreSQL STORED generated column, eliminating manual
--      arithmetic errors while maintaining 3NF integrity.
--    - UNIQUE (sale_id, product_id) prevents accidental duplicate line pastes.
-- -----------------------------------------------------------------------------
CREATE TABLE sale_items (
    sale_item_id       SERIAL         PRIMARY KEY,
    sale_id            INTEGER        NOT NULL,
    product_id         INTEGER        NOT NULL,
    unit_price_at_sale NUMERIC(10, 2) NOT NULL,
    quantity_sold      INTEGER        NOT NULL,
    line_total         NUMERIC(10, 2) GENERATED ALWAYS AS (unit_price_at_sale * quantity_sold) STORED,
    CONSTRAINT fk_sale_items_sale
        FOREIGN KEY (sale_id)
        REFERENCES sales (sale_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_sale_items_product
        FOREIGN KEY (product_id)
        REFERENCES products (product_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_sale_items_price_positive
        CHECK (unit_price_at_sale > 0),
    CONSTRAINT chk_sale_items_quantity_positive
        CHECK (quantity_sold > 0),
    CONSTRAINT uq_sale_items_sale_product
        UNIQUE (sale_id, product_id)
);

-- -----------------------------------------------------------------------------
-- Helpful Indexes on Foreign Keys & Frequent Filter Columns
-- -----------------------------------------------------------------------------
CREATE INDEX idx_pharmacists_branch_id ON pharmacists (branch_id);
CREATE INDEX idx_products_category_id  ON products (category_id);
CREATE INDEX idx_sales_sale_date       ON sales (sale_date);
CREATE INDEX idx_sales_branch_id       ON sales (branch_id);
CREATE INDEX idx_sales_pharmacist_id   ON sales (pharmacist_id);
CREATE INDEX idx_sales_customer_id     ON sales (customer_id);
CREATE INDEX idx_sale_items_sale_id    ON sale_items (sale_id);
CREATE INDEX idx_sale_items_product_id ON sale_items (product_id);
