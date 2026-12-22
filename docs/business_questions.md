# Dawaya Pharmacy - Business Questions

**From:** Tarek El-Sayed, VP of Operations  
**Data:** your normalized database, loaded from `flat_sales_export.csv` (1 July - 30 September 2026). All amounts are in Egyptian pounds (EGP).

For each question, write the SQL query (save all of them in `queries.sql`) and one or two sentences of business insight.

---

## Part 1: Filtering and sorting (`WHERE`, `AND`/`OR`, `ORDER BY`)

### Question 1
List every product whose current unit price is above EGP 300, with its category, sorted from the most expensive.

```sql
-- your query
```

**Business insight:**


### Question 2
List all transactions at Dawaya Heliopolis in August 2026 with their date, pharmacist and payment method, newest first.

```sql
-- your query
```

**Business insight:**


### Question 3
List the guest checkouts (no loyalty customer) that were paid in cash at Dawaya Nasr City or Dawaya Dokki, sorted by date.

```sql
-- your query
```

**Business insight:**


---

## Part 2: Aggregation (`GROUP BY`, `HAVING`, `SUM`, `COUNT`, `AVG`)

### Question 4
For each branch, show the total revenue and the number of transactions. Show only branches with more than 35 transactions, highest revenue first.

```sql
-- your query
```

**Business insight:**


### Question 5
For each product category, show the total quantity sold and the average unit price. Show only categories with more than 90 units sold.

```sql
-- your query
```

**Business insight:**


### Question 6
For each pharmacist, show the total revenue they handled and their average transaction value. Show only pharmacists above EGP 15,000.

```sql
-- your query
```

**Business insight:**


---

## Part 3: Joins across three or more tables (`INNER JOIN`, `LEFT JOIN`, table aliases)

### Question 7
Who are the top 10 loyalty customers by total spend? Show name, phone, number of visits and total spent.

```sql
-- your query
```

**Business insight:**


### Question 8
Print an itemized receipt for transaction `TXN-7009`: date, branch, pharmacist, customer, each product with quantity, unit price and line total.

```sql
-- your query
```

**Business insight:**


### Question 9
For Dawaya Smouha, list every product sold with its category and total quantity, sorted by category and then by quantity (highest first).

```sql
-- your query
```

**Business insight:**


### Question 10
List every branch with each of its pharmacists and the revenue each pharmacist handled. Branches and pharmacists with no sales (such as the new Dawaya New Capital branch in `data_dictionary.md`) must still appear, with 0 revenue.

```sql
-- your query
```

**Business insight:**

