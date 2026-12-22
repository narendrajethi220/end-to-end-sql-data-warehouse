/*
===============================================================================
Script:     quality_checks_for_gold_layer.sql
Purpose:    Validate Gold-layer dimensions and fact sales view.

Expected:   Queries marked "Expect no results" should return zero rows.
Run after:  scripts/gold/create_gold_views.sql
===============================================================================
*/

USE gold;

-- =============================================================================
-- DIMENSION CUSTOMER CHECKS
-- =============================================================================

-- Expect no results: missing or duplicate customer keys and business IDs.
SELECT customer_id, COUNT(*) AS record_count
FROM dim_customers
GROUP BY customer_id
HAVING customer_id IS NULL
    OR customer_id = 0
    OR COUNT(*) > 1;

-- Expect no results: missing customer numbers or nonstandard gender values.
SELECT *
FROM dim_customers
WHERE customer_number IS NULL
   OR TRIM(customer_number) = ''
   OR gender NOT IN ('Male', 'Female', 'n/a');

-- Expect no results: future birth dates.
SELECT *
FROM dim_customers
WHERE birthdate > CURDATE();


-- =============================================================================
-- DIMENSION PRODUCT CHECKS
-- =============================================================================

-- Expect no results: missing or duplicate product business keys.
SELECT product_number, COUNT(*) AS record_count
FROM dim_products
GROUP BY product_number
HAVING product_number IS NULL
    OR TRIM(product_number) = ''
    OR COUNT(*) > 1;

-- Expect no results: invalid product attributes.
SELECT *
FROM dim_products
WHERE product_id IS NULL
   OR product_id = 0
   OR product_name IS NULL
   OR TRIM(product_name) = ''
   OR cost < 0
   OR product_line NOT IN ('Road', 'Mountain', 'Other Sales', 'Touring', 'n/a');


-- =============================================================================
-- FACT SALES CHECKS
-- =============================================================================

-- Expect no results: fact records without a matching customer or product key.
SELECT *
FROM fact_sales
WHERE customer_key IS NULL
   OR product_key IS NULL;

-- Expect no results: missing or invalid order and shipping dates.
SELECT *
FROM fact_sales
WHERE order_number IS NULL
   OR TRIM(order_number) = ''
   OR order_date IS NULL
   OR shipping_date IS NULL
   OR due_date IS NULL
   OR order_date > shipping_date
   OR order_date > due_date;

-- Expect no results: invalid sales measures.
SELECT *
FROM fact_sales
WHERE sales_amount IS NULL
   OR sales_amount <= 0
   OR quantity IS NULL
   OR quantity <= 0
   OR price IS NULL
   OR price <= 0
   OR sales_amount != quantity * price;

-- Review: total rows, orders, and sales value in the Gold fact view.
SELECT
    COUNT(*) AS sales_line_count,
    COUNT(DISTINCT order_number) AS order_count,
    SUM(sales_amount) AS total_sales_amount
FROM fact_sales;
