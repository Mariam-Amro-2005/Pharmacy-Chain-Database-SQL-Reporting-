-- =============================================================================
-- Dawaya Pharmacy — Q3 2026 Operational & Analytical SQL Queries (PostgreSQL)
-- =============================================================================
-- Constraints:
--   - Strictly standard PostgreSQL syntax (no CTEs, no window functions).
--   - All amounts are in Egyptian Pounds (EGP).
-- =============================================================================


-- =============================================================================
-- PART 1: OPERATIONAL FILTERING AND CONTROLS (WHERE, AND/OR, ORDER BY)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Question 1:
-- List every product whose current unit price is above EGP 300, with its
-- category, sorted from the most expensive.
--
-- Business Insight:
-- Ten of Dawaya's 32 SKUs are priced above EGP 300, led by La Roche-Posay
-- Anthelios SPF50 (EGP 1,120) and Lantus SoloStar Pen (EGP 990). Skin Care
-- dominates the premium tier with three of the top five items, highlighting
-- dermocosmetics and chronic diabetes care as Dawaya's highest-ticket lines.
-- -----------------------------------------------------------------------------
SELECT
    p.product_sku,
    p.product_name,
    c.category_name,
    p.unit_price
FROM products p
INNER JOIN categories c
    ON c.category_id = p.category_id
WHERE p.unit_price > 300
ORDER BY p.unit_price DESC, p.product_name ASC;


-- -----------------------------------------------------------------------------
-- Question 2:
-- List all transactions at Dawaya Heliopolis in August 2026 with their date,
-- pharmacist and payment method, newest first.
--
-- Business Insight:
-- Dawaya Heliopolis recorded 21 transactions in August 2026, with Cash making
-- up 62% (13 sales) versus 24% Card (5) and 14% InstaPay (3). Checkout volume
-- was balanced between Amina Mansour (12) and Mohamed Saber (9), showing solid
-- shift coverage alongside clear room to encourage digital payments.
-- -----------------------------------------------------------------------------
SELECT
    s.transaction_code,
    s.sale_date,
    ph.pharmacist_name,
    s.payment_method
FROM sales s
INNER JOIN branches b
    ON b.branch_id = s.branch_id
INNER JOIN pharmacists ph
    ON ph.pharmacist_id = s.pharmacist_id
WHERE b.branch_name = 'Dawaya Heliopolis'
  AND s.sale_date >= '2026-08-01 00:00:00'
  AND s.sale_date <  '2026-09-01 00:00:00'
ORDER BY s.sale_date DESC;


-- -----------------------------------------------------------------------------
-- Question 3:
-- List the guest checkouts (no loyalty customer) that were paid in cash at
-- Dawaya Nasr City or Dawaya Dokki, sorted by date.
--
-- Business Insight:
-- Eleven walk-in cash checkouts occurred across the two branches, concentrated
-- at Dawaya Nasr City (8 of 11) versus Dawaya Dokki (3 of 11). Because most
-- occurred during late-afternoon and evening hours, prompting loyalty sign-ups
-- at the till during peak shifts in Nasr City offers the quickest conversion win.
-- -----------------------------------------------------------------------------
SELECT
    s.transaction_code,
    s.sale_date,
    b.branch_name,
    s.payment_method
FROM sales s
INNER JOIN branches b
    ON b.branch_id = s.branch_id
WHERE s.customer_id IS NULL
  AND s.payment_method = 'Cash'
  AND (b.branch_name = 'Dawaya Nasr City' OR b.branch_name = 'Dawaya Dokki')
ORDER BY s.sale_date ASC;


-- =============================================================================
-- PART 2: REVENUE AND VOLUME AGGREGATIONS (GROUP BY, HAVING, SUM, COUNT, AVG)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Question 4:
-- For each branch, show the total revenue and the number of transactions.
-- Show only branches with more than 35 transactions, highest revenue first.
--
-- Business Insight:
-- Four of the six active branches surpassed 35 transactions—three in Cairo
-- (Nasr City, Heliopolis, Maadi) plus Mansoura—collectively generating
-- EGP 172,734.20 (~80% of chain revenue). Dokki (26) and Smouha (33) fell
-- below the threshold and warrant targeted local promotions.
-- -----------------------------------------------------------------------------
SELECT
    b.city,
    b.branch_code,
    b.branch_name,
    COUNT(DISTINCT s.sale_id) AS transaction_count,
    SUM(si.line_total)        AS total_revenue
FROM branches b
INNER JOIN sales s
    ON s.branch_id = b.branch_id
INNER JOIN sale_items si
    ON si.sale_id = s.sale_id
GROUP BY b.branch_id
HAVING COUNT(DISTINCT s.sale_id) > 35
ORDER BY total_revenue DESC;


-- -----------------------------------------------------------------------------
-- Question 5:
-- For each product category, show the total quantity sold and the average
-- unit price. Show only categories with more than 90 units sold.
--
-- Business Insight:
-- Six of nine categories exceeded 90 units sold: Cold & Flu (137 units, avg
-- EGP 55.52) and Pain Relief (102 units, avg EGP 63.14) are high-frequency
-- traffic drivers, while Baby Care, Diabetes, and Vitamins & Supplements
-- combine strong unit demand with high unit prices to anchor chain revenue.
-- -----------------------------------------------------------------------------
SELECT
    c.category_name,
    SUM(si.quantity_sold)                AS total_quantity_sold,
    ROUND(AVG(si.unit_price_at_sale), 2) AS avg_unit_price,
    SUM(si.line_total)                   AS total_revenue
FROM categories c
INNER JOIN products p
    ON p.category_id = c.category_id
INNER JOIN sale_items si
    ON si.product_id = p.product_id
GROUP BY c.category_id
HAVING SUM(si.quantity_sold) > 90
ORDER BY total_quantity_sold DESC;


-- -----------------------------------------------------------------------------
-- Question 6:
-- For each pharmacist, show the total revenue they handled and their average
-- transaction value. Show only pharmacists above EGP 15,000.
--
-- Business Insight:
-- Six pharmacists exceeded EGP 15,000 in sales—five in Cairo (Heliopolis,
-- Nasr City, Maadi) plus Salma Abdelrahman in Mansoura—led by Amina Mansour
-- (EGP 31,348.00). Karim Fathy (EGP 967.26 avg) and Mohamed Saber (EGP 927.28
-- avg) achieved the highest average baskets, reflecting strong upselling.
-- -----------------------------------------------------------------------------
SELECT
    b.city,
    b.branch_name,
    ph.pharmacist_code,
    ph.pharmacist_name,
    COUNT(DISTINCT s.sale_id)                                AS transaction_count,
    SUM(si.line_total)                                       AS total_revenue,
    ROUND(SUM(si.line_total) / COUNT(DISTINCT s.sale_id), 2) AS avg_transaction_value
FROM pharmacists ph
INNER JOIN branches b
    ON b.branch_id = ph.branch_id
INNER JOIN sales s
    ON s.pharmacist_id = ph.pharmacist_id
INNER JOIN sale_items si
    ON si.sale_id = s.sale_id
GROUP BY ph.pharmacist_id, b.branch_id
HAVING SUM(si.line_total) > 15000
ORDER BY total_revenue DESC;


-- =============================================================================
-- PART 3: CROSS-ENTITY COMMERCIAL INTELLIGENCE (INNER JOIN, LEFT JOIN)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Question 7:
-- Who are the top 10 loyalty customers by total spend?
-- Show name, phone, number of visits and total spent.
--
-- Business Insight:
-- The top 10 loyalty members spent EGP 48,837.00 combined (~22.6% of total
-- chain revenue), led by Tarek Lotfy (EGP 5,627.00 over 6 visits) and frequent
-- visitor Hassan Mansour (7 visits, EGP 4,835.00). Rania Soliman spent EGP
-- 5,464.00 across just 2 visits (EGP 2,732.00/trip), signaling prime VIP value.
-- -----------------------------------------------------------------------------
SELECT
    cu.customer_code,
    cu.customer_name,
    cu.customer_phone,
    COUNT(DISTINCT s.sale_id)                                AS visit_count,
    SUM(si.line_total)                                       AS total_spent,
    ROUND(SUM(si.line_total) / COUNT(DISTINCT s.sale_id), 2) AS avg_spend_per_visit
FROM customers cu
INNER JOIN sales s
    ON s.customer_id = cu.customer_id
INNER JOIN sale_items si
    ON si.sale_id = s.sale_id
GROUP BY cu.customer_id
ORDER BY total_spent DESC
LIMIT 10;


-- -----------------------------------------------------------------------------
-- Question 8:
-- Print an itemized receipt for transaction TXN-7009: date, branch,
-- pharmacist, customer, each product with quantity, unit price and line total.
--
-- Business Insight:
-- Transaction TXN-7009 at Dawaya Smouha (Dina El-Gamal serving Aya Farouk via
-- InstaPay) totaled EGP 1,624.00 across 4 products (8 units). A single premium
-- Skin Care item (La Roche-Posay Anthelios SPF50 at EGP 1,120.00) generated
-- 69% of the receipt value, showing how dermocosmetics cross-selling lifts baskets.
-- -----------------------------------------------------------------------------
SELECT
    s.transaction_code,
    s.sale_date,
    b.branch_name,
    ph.pharmacist_name,
    COALESCE(cu.customer_name, 'Guest') AS customer_name,
    s.payment_method,
    p.product_sku,
    p.product_name,
    si.quantity_sold,
    si.unit_price_at_sale,
    si.line_total
FROM sales s
INNER JOIN branches b
    ON b.branch_id = s.branch_id
INNER JOIN pharmacists ph
    ON ph.pharmacist_id = s.pharmacist_id
LEFT JOIN customers cu
    ON cu.customer_id = s.customer_id
INNER JOIN sale_items si
    ON si.sale_id = s.sale_id
INNER JOIN products p
    ON p.product_id = si.product_id
WHERE s.transaction_code = 'TXN-7009'
ORDER BY si.sale_item_id ASC;


-- -----------------------------------------------------------------------------
-- Question 9:
-- For Dawaya Smouha, list every product sold with its category and total
-- quantity, sorted by category and then by quantity (highest first).
--
-- Business Insight:
-- Dawaya Smouha sold 90 units across 26 of Dawaya's 32 SKUs, led by Cold & Flu
-- (19 units, topped by Otrivin Adult Nasal Spray at 8), Cardiovascular (14),
-- and Vitamins & Supplements (12). Six SKUs—including Pain Relief staples like
-- Panadol Extra and Cataflam—had zero sales, signaling possible stockouts.
-- -----------------------------------------------------------------------------
SELECT
    c.category_name,
    p.product_sku,
    p.product_name,
    SUM(si.quantity_sold) AS total_quantity_sold,
    SUM(si.line_total)    AS total_revenue
FROM branches b
INNER JOIN sales s
    ON s.branch_id = b.branch_id
INNER JOIN sale_items si
    ON si.sale_id = s.sale_id
INNER JOIN products p
    ON p.product_id = si.product_id
INNER JOIN categories c
    ON c.category_id = p.category_id
WHERE b.branch_name = 'Dawaya Smouha'
GROUP BY c.category_id, p.product_id
ORDER BY c.category_name ASC, total_quantity_sold DESC, p.product_name ASC;


-- -----------------------------------------------------------------------------
-- Question 10:
-- List every branch with each of its pharmacists and the revenue each
-- pharmacist handled. Branches and pharmacists with no sales (such as the new
-- Dawaya New Capital branch in data_dictionary.md) must still appear, with
-- 0 revenue.
--
-- Business Insight:
-- Cairo anchors two-thirds of chain revenue (EGP 142,234.20, or 65.8%, across
-- Heliopolis, Maadi, and Nasr City), while wide revenue gaps between paired
-- pharmacists at Heliopolis, Maadi, Smouha, and Mansoura point to shift or
-- coaching opportunities. Including Dawaya New Capital (BR-07) and Mai Hossam
-- (PH-0113) at EGP 0.00 provides a clean baseline for tracking launch ramp-up.
-- -----------------------------------------------------------------------------
SELECT
    b.city,
    b.branch_code,
    b.branch_name,
    ph.pharmacist_code,
    ph.pharmacist_name,
    COALESCE(SUM(si.line_total), 0.00) AS total_revenue
FROM branches b
LEFT JOIN pharmacists ph
    ON ph.branch_id = b.branch_id
LEFT JOIN sales s
    ON s.pharmacist_id = ph.pharmacist_id
LEFT JOIN sale_items si
    ON si.sale_id = s.sale_id
GROUP BY b.branch_id, ph.pharmacist_id
ORDER BY b.city ASC, b.branch_name ASC, total_revenue DESC;
