# Dawaya Pharmacy - Business Questions

**From:** Tarek El-Sayed, VP of Operations  
**Data:** your normalized database, loaded from `flat_sales_export.csv` (1 July - 30 September 2026). All amounts are in Egyptian pounds (EGP).

For each question, write the SQL query (save all of them in `queries.sql`) and one or two sentences of business insight.

---

## Part 1: Filtering and sorting (`WHERE`, `AND`/`OR`, `ORDER BY`)

### Question 1
List every product whose current unit price is above EGP 300, with its category, sorted from the most expensive.

```sql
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
```

**Business insight:**
Ten of Dawaya's 32 SKUs are priced above EGP 300, led by La Roche-Posay Anthelios SPF50 (EGP 1,120) and Lantus SoloStar Pen (EGP 990). Skin Care dominates the premium tier with three of the top five items, highlighting dermocosmetics and chronic diabetes care as Dawaya's highest-ticket product lines.

### Question 2
List all transactions at Dawaya Heliopolis in August 2026 with their date, pharmacist and payment method, newest first.

```sql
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
```

**Business insight:**
Dawaya Heliopolis recorded 21 transactions in August 2026, with Cash accounting for 62% (13 transactions) compared to 24% Card (5) and 14% InstaPay (3). Checkout volume was shared steadily between Amina Mansour (12 sales) and Mohamed Saber (9 sales), showing balanced shift coverage alongside clear room to encourage digital payments.

### Question 3
List the guest checkouts (no loyalty customer) that were paid in cash at Dawaya Nasr City or Dawaya Dokki, sorted by date.

```sql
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
```

**Business insight:**
Eleven walk-in cash transactions occurred across the two branches, heavily concentrated at Dawaya Nasr City (8 of 11) versus Dawaya Dokki (3 of 11). Because most of these uncaptured checkouts take place during late-afternoon and evening hours, prompting loyalty enrollment at the till during peak shifts in Nasr City offers the quickest conversion win.

---

## Part 2: Aggregation (`GROUP BY`, `HAVING`, `SUM`, `COUNT`, `AVG`)

### Question 4
For each branch, show the total revenue and the number of transactions. Show only branches with more than 35 transactions, highest revenue first.

```sql
SELECT
    b.branch_code,
    b.branch_name,
    COUNT(DISTINCT s.sale_id) AS transaction_count,
    SUM(si.line_total)        AS total_revenue
FROM branches b
INNER JOIN sales s
    ON s.branch_id = b.branch_id
INNER JOIN sale_items si
    ON si.sale_id = s.sale_id
GROUP BY b.branch_id, b.branch_code, b.branch_name
HAVING COUNT(DISTINCT s.sale_id) > 35
ORDER BY total_revenue DESC;
```

**Business insight:**
Four of the six active branches surpassed 35 transactions—led by Dawaya Nasr City (72 transactions, EGP 56,864.60) and Dawaya Heliopolis (63 transactions, EGP 49,893.60)—collectively generating EGP 172,734.20 (~80% of chain revenue). Dawaya Dokki (26 transactions) and Dawaya Smouha (33 transactions) fell below the threshold and warrant targeted local promotions to lift footfall.

### Question 5
For each product category, show the total quantity sold and the average unit price. Show only categories with more than 90 units sold.

```sql
SELECT
    c.category_name,
    SUM(si.quantity_sold)                AS total_quantity_sold,
    ROUND(AVG(si.unit_price_at_sale), 2) AS avg_unit_price
FROM categories c
INNER JOIN products p
    ON p.category_id = c.category_id
INNER JOIN sale_items si
    ON si.product_id = p.product_id
GROUP BY c.category_id, c.category_name
HAVING SUM(si.quantity_sold) > 90
ORDER BY total_quantity_sold DESC;
```

**Business insight:**
Six of nine categories exceeded 90 units sold: Cold & Flu (137 units, avg EGP 55.52) and Pain Relief (102 units, avg EGP 63.14) act as high-frequency traffic drivers, while Diabetes (96 units, avg EGP 433.29), Baby Care (124 units, avg EGP 369.96), and Vitamins & Supplements (114 units, avg EGP 354.16) combine strong demand with high unit prices to anchor overall revenue.

### Question 6
For each pharmacist, show the total revenue they handled and their average transaction value. Show only pharmacists above EGP 15,000.

```sql
SELECT
    ph.pharmacist_code,
    ph.pharmacist_name,
    COUNT(DISTINCT s.sale_id)                                AS transaction_count,
    SUM(si.line_total)                                       AS total_revenue,
    ROUND(SUM(si.line_total) / COUNT(DISTINCT s.sale_id), 2) AS avg_transaction_value
FROM pharmacists ph
INNER JOIN sales s
    ON s.pharmacist_id = ph.pharmacist_id
INNER JOIN sale_items si
    ON si.sale_id = s.sale_id
GROUP BY ph.pharmacist_id, ph.pharmacist_code, ph.pharmacist_name
HAVING SUM(si.line_total) > 15000
ORDER BY total_revenue DESC;
```

**Business insight:**
Six pharmacists exceeded EGP 15,000 in sales, led by Amina Mansour (EGP 31,348.00 across 43 transactions) and Mostafa Ramadan (EGP 29,635.00 across 37 transactions). Notably, Karim Fathy (EGP 967.26 avg) and Mohamed Saber (EGP 927.28 avg) achieved the largest average basket sizes despite fewer checkouts, demonstrating consultative cross-selling practices worth sharing across teams.

---

## Part 3: Joins across three or more tables (`INNER JOIN`, `LEFT JOIN`, table aliases)

### Question 7
Who are the top 10 loyalty customers by total spend? Show name, phone, number of visits and total spent.

```sql
SELECT
    cu.customer_code,
    cu.customer_name,
    cu.customer_phone,
    COUNT(DISTINCT s.sale_id) AS visit_count,
    SUM(si.line_total)        AS total_spent
FROM customers cu
INNER JOIN sales s
    ON s.customer_id = cu.customer_id
INNER JOIN sale_items si
    ON si.sale_id = s.sale_id
GROUP BY cu.customer_id, cu.customer_code, cu.customer_name, cu.customer_phone
ORDER BY total_spent DESC
LIMIT 10;
```

**Business insight:**
The top 10 loyalty members spent EGP 48,837.00 combined (~22.6% of total chain revenue), led by Tarek Lotfy (EGP 5,627.00 across 6 visits) and frequent shopper Hassan Mansour (7 visits, EGP 4,835.00). Rania Soliman stands out with EGP 5,464.00 across just 2 visits (EGP 2,732.00 per trip), making high-value VIP retention incentives especially impactful for this cohort.

### Question 8
Print an itemized receipt for transaction `TXN-7009`: date, branch, pharmacist, customer, each product with quantity, unit price and line total.

```sql
SELECT
    s.transaction_code,
    s.sale_date,
    b.branch_name,
    ph.pharmacist_name,
    COALESCE(cu.customer_name, 'Guest') AS customer_name,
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
```

**Business insight:**
Transaction `TXN-7009` at Dawaya Smouha (served by Dina El-Gamal to loyalty customer Aya Farouk) totaled EGP 1,624.00 across four products and eight units. A single premium Skin Care item (La Roche-Posay Anthelios SPF50 at EGP 1,120.00) generated 69% of the receipt's value, illustrating how dermocosmetics pairings dramatically lift routine Cold & Flu and supplement baskets.

### Question 9
For Dawaya Smouha, list every product sold with its category and total quantity, sorted by category and then by quantity (highest first).

```sql
SELECT
    c.category_name,
    p.product_sku,
    p.product_name,
    SUM(si.quantity_sold) AS total_quantity_sold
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
GROUP BY c.category_name, p.product_sku, p.product_name
ORDER BY c.category_name ASC, total_quantity_sold DESC, p.product_name ASC;
```

**Business insight:**
Dawaya Smouha sold 90 units across 26 of Dawaya's 32 SKUs, led by Cold & Flu (19 units, topped by Otrivin Adult Nasal Spray at 8 units), Cardiovascular (14 units), and Vitamins & Supplements (12 units). Six catalog SKUs recorded zero sales at Smouha—including staples like Panadol Extra and Cataflam in Pain Relief—pointing to potential stockouts or assortment gaps worth auditing.

### Question 10
List every branch with each of its pharmacists and the revenue each pharmacist handled. Branches and pharmacists with no sales (such as the new Dawaya New Capital branch in `data_dictionary.md`) must still appear, with 0 revenue.

```sql
SELECT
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
GROUP BY b.branch_id, b.branch_code, b.branch_name, ph.pharmacist_id, ph.pharmacist_code, ph.pharmacist_name
ORDER BY b.branch_code ASC, total_revenue DESC;
```

**Business insight:**
Chain revenue is heavily concentrated in Cairo (Nasr City EGP 56,864.60 and Heliopolis EGP 49,893.60), with pronounced revenue gaps between paired pharmacists at branches like Heliopolis, Maadi, and Mansoura that suggest uneven shift demand or coaching opportunities. Surfacing Dawaya New Capital (`BR-07`) and Mai Hossam (`PH-0113`) at EGP 0.00 via `LEFT JOIN` confirms the normalized schema cleanly tracks newly opened branches and staff prior to their first sale.
