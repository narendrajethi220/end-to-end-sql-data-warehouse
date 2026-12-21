/*
===============================================================================
Script:     quality_checks_for_silver_layer.sql
Purpose:    Validate data quality after loading the Silver layer.

Expected:   Queries marked "Expect no results" should return zero rows.
Run after:  CALL silver.usp_load_silver();
===============================================================================
*/

USE silver;

-- =============================================================================
-- CRM CUSTOMER CHECKS
-- =============================================================================

-- Expect no results: duplicate or invalid customer IDs.
SELECT cst_id, COUNT(*) AS record_count
FROM crm_cust_info
GROUP BY cst_id
HAVING cst_id IS NULL OR cst_id = 0 OR COUNT(*) > 1;

-- Expect no results: untrimmed customer text values.
SELECT *
FROM crm_cust_info
WHERE cst_key != TRIM(cst_key)
   OR cst_firstname != TRIM(cst_firstname)
   OR cst_lastname != TRIM(cst_lastname);

-- Expect no results: nonstandard marital status or gender values.
SELECT *
FROM crm_cust_info
WHERE cst_marital_status NOT IN ('Married', 'Single', 'n/a')
   OR cst_gndr NOT IN ('Male', 'Female', 'n/a');


-- =============================================================================
-- CRM PRODUCT CHECKS
-- =============================================================================

-- Expect no results: invalid product identifiers or negative product costs.
SELECT *
FROM crm_prd_info
WHERE prd_id IS NULL
   OR prd_id = 0
   OR prd_key IS NULL
   OR TRIM(prd_key) = ''
   OR prd_cost < 0;

-- Expect no results: product end date occurs before its start date.
SELECT *
FROM crm_prd_info
WHERE prd_end_dt IS NOT NULL
  AND prd_end_dt < prd_start_dt;

-- Expect no results: nonstandard product-line values.
SELECT *
FROM crm_prd_info
WHERE prd_line NOT IN ('Road', 'Mountain', 'Other Sales', 'Touring', 'n/a');


-- =============================================================================
-- CRM SALES CHECKS
-- =============================================================================

-- Expect no results: sales dates are missing or occur in an invalid sequence.
SELECT *
FROM crm_sales_details
WHERE sls_order_dt IS NULL
   OR sls_ship_dt IS NULL
   OR sls_due_dt IS NULL
   OR sls_order_dt > sls_ship_dt
   OR sls_order_dt > sls_due_dt;

-- Expect no results: sales measures are missing or invalid.
SELECT *
FROM crm_sales_details
WHERE sls_sales IS NULL
   OR sls_sales <= 0
   OR sls_price IS NULL
   OR sls_price <= 0
   OR sls_quantity IS NULL
   OR sls_quantity <= 0;

-- Expect no results: sales amount does not match quantity multiplied by price.
SELECT *
FROM crm_sales_details
WHERE sls_sales != sls_quantity * sls_price;

-- Expect no results: customer ID is invalid or absent from the Silver customer table.
SELECT s.*
FROM crm_sales_details AS s
WHERE s.sls_cust_id IS NULL
   OR s.sls_cust_id = 0
   OR NOT EXISTS (
       SELECT 1
       FROM crm_cust_info AS c
       WHERE c.cst_id = s.sls_cust_id
   );

-- Manual spot check: corrected sales and price should be 10 and 5 respectively.
SELECT *
FROM crm_sales_details
WHERE sls_ord_num = 'SO51259';


-- =============================================================================
-- ERP CUSTOMER CHECKS
-- =============================================================================

-- Expect no results: duplicate, missing, invalid, or unclean customer IDs.
SELECT cid, COUNT(*) AS record_count
FROM erp_cust_az12
GROUP BY cid
HAVING cid IS NULL
    OR cid = '0'
    OR cid LIKE 'NAS%'
    OR COUNT(*) > 1;

-- Expect no results: future birth dates, blank genders, or untrimmed genders.
SELECT *
FROM erp_cust_az12
WHERE bdate > CURDATE()
   OR gen IS NULL
   OR TRIM(gen) = ''
   OR gen != TRIM(gen);

-- Expect no results: nonstandard gender values.
SELECT *
FROM erp_cust_az12
WHERE gen NOT IN ('Male', 'Female', 'n/a');

-- Review record counts: total non-null IDs should equal distinct IDs.
SELECT
    COUNT(cid) AS non_null_customer_ids,
    COUNT(DISTINCT cid) AS distinct_customer_ids
FROM erp_cust_az12;


-- =============================================================================
-- ERP LOCATION CHECKS
-- =============================================================================

-- Expect no results: unclean customer IDs or country values.
SELECT *
FROM erp_loc_a101
WHERE cid IS NULL
   OR TRIM(cid) = ''
   OR cid LIKE '%-%'
   OR cntry IS NULL
   OR TRIM(cntry) = ''
   OR cntry IN ('DE', 'US', 'USA');


-- =============================================================================
-- ERP PRODUCT-CATEGORY CHECKS
-- =============================================================================

-- Expect no results: missing category attributes or unclean maintenance values.
SELECT *
FROM erp_px_cat_g1v2
WHERE id IS NULL
   OR TRIM(id) = ''
   OR cat IS NULL
   OR TRIM(cat) = ''
   OR subcat IS NULL
   OR TRIM(subcat) = ''
   OR maintenance IS NULL
   OR maintenance != TRIM(maintenance);
