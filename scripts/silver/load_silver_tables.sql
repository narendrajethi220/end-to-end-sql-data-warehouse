/*
===============================================================================
Script:     load_silver_tables.sql
Purpose:    Transform CRM and ERP source data from Bronze to Silver.

WARNING:    This script truncates the listed Silver tables before loading them.
===============================================================================
*/

USE silver;

DROP PROCEDURE IF EXISTS usp_load_silver;

DELIMITER //

CREATE PROCEDURE usp_load_silver()
BEGIN
    DECLARE v_batch_start_time DATETIME;
    DECLARE v_batch_end_time DATETIME;
    DECLARE v_load_start_time DATETIME;
    DECLARE v_load_end_time DATETIME;
    DECLARE v_current_step VARCHAR(100);
    DECLARE v_error_code INT;
    DECLARE v_sql_state CHAR(5);
    DECLARE v_error_message TEXT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_error_code = MYSQL_ERRNO,
            v_sql_state = RETURNED_SQLSTATE,
            v_error_message = MESSAGE_TEXT;

        SET v_batch_end_time = NOW();

        INSERT INTO error_db.error_log (
            error_code,
            error_message,
            error_source
        )
        VALUES (
            v_error_code,
            CONCAT('SQLSTATE: ', v_sql_state, ' | ', v_error_message),
            CONCAT('silver.usp_load_silver | ', v_current_step)
        );

        SELECT
            'FAILED' AS status,
            v_current_step AS failed_step,
            v_batch_start_time AS batch_start_time,
            v_batch_end_time AS batch_end_time,
            TIMESTAMPDIFF(SECOND, v_batch_start_time, v_batch_end_time) AS duration_seconds;
    END;

    SET v_batch_start_time = NOW();

    SELECT '=============================================' AS status;
    SELECT 'Loading Silver layer' AS status;
    SELECT CONCAT('Batch started: ', v_batch_start_time) AS status;
    SELECT '=============================================' AS status;

-- Reload the Silver customer table from the Bronze source.
SET v_current_step = 'crm_cust_info';
SET v_load_start_time = NOW();
SELECT CONCAT('Loading table: ', v_current_step) AS status;
TRUNCATE TABLE crm_cust_info;

INSERT INTO crm_cust_info (
    cst_id,
    cst_key,
    cst_firstname,
    cst_lastname,
    cst_marital_status,
    cst_gndr,
    cst_create_date
)
SELECT
    cst_id,
    -- Remove leading and trailing spaces from source text fields.
    TRIM(cst_key) AS cst_key,
    NULLIF(TRIM(cst_firstname), '') AS cst_firstname,
    NULLIF(TRIM(cst_lastname), '') AS cst_lastname,
    CASE UPPER(TRIM(cst_marital_status))
        WHEN 'M' THEN 'Married'
        WHEN 'S' THEN 'Single'
        ELSE 'n/a'
    END AS cst_marital_status, -- Normalize marital status to readable format
    CASE UPPER(TRIM(cst_gndr))
        WHEN 'M' THEN 'Male'
        WHEN 'F' THEN 'Female'
        ELSE 'n/a'
    END AS cst_gndr, -- Normalize gender to readable format
    cst_create_date
FROM (
    SELECT
        b.*,
        -- Keep only the most recent record for each customer to avoid duplicates and invalid record.
        ROW_NUMBER() OVER (
            PARTITION BY cst_id
            ORDER BY cst_create_date DESC
        ) AS latest_record
    FROM bronze.crm_cust_info AS b
    -- Exclude records with missing or invalid customer IDs.
    WHERE cst_id IS NOT NULL AND cst_id != 0
) AS ranked_customers
WHERE latest_record = 1;

-- Verify the number of transformed customer records.
SELECT COUNT(*) AS crm_cust_info_row_count FROM crm_cust_info;
SET v_load_end_time = NOW();
SELECT
    v_current_step AS table_name,
    v_load_start_time AS load_start_time,
    v_load_end_time AS load_end_time,
    TIMESTAMPDIFF(SECOND, v_load_start_time, v_load_end_time) AS duration_seconds;


-- Reload the Silver product table from the Bronze source.
SET v_current_step = 'crm_prd_info';
SET v_load_start_time = NOW();
SELECT CONCAT('Loading table: ', v_current_step) AS status;
TRUNCATE TABLE crm_prd_info;

INSERT INTO crm_prd_info (
    prd_id,
    cat_id,
    prd_key,
    prd_nm,
    prd_cost,
    prd_line,
    prd_start_dt,
    prd_end_dt
)
SELECT
    b.prd_id,
    -- Derive the category identifier from the product key.
    REPLACE(SUBSTRING(b.prd_key, 1, 5), '-', '_') AS cat_id,
    -- Remove the category prefix from the product key.
    SUBSTRING(b.prd_key, 7) AS prd_key,
    -- Remove leading and trailing spaces from the product name.
    TRIM(b.prd_nm) AS prd_nm,
    -- Replace missing or negative costs with zero.
    CASE
        WHEN b.prd_cost IS NULL THEN 0
        WHEN b.prd_cost < 0 THEN 0
        ELSE b.prd_cost
    END AS prd_cost,
    -- Standardize product-line codes.
    CASE UPPER(TRIM(b.prd_line))
        WHEN 'R' THEN 'Road'
        WHEN 'M' THEN 'Mountain'
        WHEN 'S' THEN 'Other Sales'
        WHEN 'T' THEN 'Touring'
        ELSE 'n/a'
    END AS prd_line,
    CAST(b.prd_start_dt AS DATE) AS prd_start_dt,
    -- Derive the end date from the following version's start date.
    CAST(
        DATE_SUB(
            LEAD(b.prd_start_dt) OVER (
                PARTITION BY b.prd_key
                ORDER BY b.prd_start_dt
            ),
            INTERVAL 1 DAY
        ) AS DATE
    ) AS prd_end_dt
FROM bronze.crm_prd_info AS b;

-- Verify the number of transformed product records.
SELECT COUNT(*) AS crm_prd_info_row_count FROM crm_prd_info;
SET v_load_end_time = NOW();
SELECT
    v_current_step AS table_name,
    v_load_start_time AS load_start_time,
    v_load_end_time AS load_end_time,
    TIMESTAMPDIFF(SECOND, v_load_start_time, v_load_end_time) AS duration_seconds;


-- Reload the Silver sales table from the Bronze source.
SET v_current_step = 'crm_sales_details';
SET v_load_start_time = NOW();
SELECT CONCAT('Loading table: ', v_current_step) AS status;
TRUNCATE TABLE crm_sales_details;

INSERT INTO crm_sales_details (
    sls_ord_num,
    sls_prd_key,
    sls_cust_id,
    sls_order_dt,
    sls_ship_dt,
    sls_due_dt,
    sls_sales,
    sls_quantity,
    sls_price
)
SELECT
    b.sls_ord_num,
    b.sls_prd_key,
    b.sls_cust_id,
    -- Convert valid YYYYMMDD source values to dates.
    CASE
        WHEN b.sls_order_dt = 0 OR CHAR_LENGTH(b.sls_order_dt) != 8 THEN NULL
        ELSE STR_TO_DATE(b.sls_order_dt, '%Y%m%d')
    END AS sls_order_dt,
    CASE
        WHEN b.sls_ship_dt = 0 OR CHAR_LENGTH(b.sls_ship_dt) != 8 THEN NULL
        ELSE STR_TO_DATE(b.sls_ship_dt, '%Y%m%d')
    END AS sls_ship_dt,
    CASE
        WHEN b.sls_due_dt = 0 OR CHAR_LENGTH(b.sls_due_dt) != 8 THEN NULL
        ELSE STR_TO_DATE(b.sls_due_dt, '%Y%m%d')
    END AS sls_due_dt,
    -- Recalculate invalid sales values from quantity and the corrected price.
    CASE
        WHEN b.sls_sales IS NULL
            OR b.sls_sales <= 0
            OR b.sls_sales != b.sls_quantity * b.corrected_price
            THEN b.sls_quantity * b.corrected_price
        ELSE b.sls_sales
    END AS sls_sales,
    b.sls_quantity,
    b.corrected_price AS sls_price
FROM (
    SELECT
        b.*,
        -- Derive a corrected price from sales and quantity when needed.
        CASE
            WHEN b.sls_price IS NULL OR b.sls_price <= 0
                THEN b.sls_sales / NULLIF(b.sls_quantity, 0)
            ELSE b.sls_price
        END AS corrected_price
    FROM bronze.crm_sales_details AS b
) AS b;

-- Verify the number of transformed sales records.
SELECT COUNT(*) AS crm_sales_details_row_count FROM crm_sales_details;
SET v_load_end_time = NOW();
SELECT
    v_current_step AS table_name,
    v_load_start_time AS load_start_time,
    v_load_end_time AS load_end_time,
    TIMESTAMPDIFF(SECOND, v_load_start_time, v_load_end_time) AS duration_seconds;


-- Reload the Silver ERP customer table from the Bronze source.
SET v_current_step = 'erp_cust_az12';
SET v_load_start_time = NOW();
SELECT CONCAT('Loading table: ', v_current_step) AS status;
TRUNCATE TABLE erp_cust_az12;

INSERT INTO erp_cust_az12 (
    cid,
    bdate,
    gen
)
SELECT
    -- Remove the NAS source-system prefix from the customer ID.
    CASE
        WHEN b.cid LIKE 'NAS%' THEN SUBSTRING(b.cid, 4, LENGTH(b.cid))
        ELSE b.cid
    END AS cid,
    -- Replace future birth dates with NULL.
    CASE
        WHEN b.bdate > CURDATE() THEN NULL
        ELSE b.bdate
    END AS bdate,
    -- Standardize gender values.
    CASE
        WHEN UPPER(TRIM(REPLACE(b.gen, '\r', ''))) IN ('F', 'FEMALE') THEN 'Female'
        WHEN UPPER(TRIM(REPLACE(b.gen, '\r', ''))) IN ('M', 'MALE') THEN 'Male'
        ELSE 'n/a'
    END AS gen
FROM bronze.erp_cust_az12 AS b;

-- Verify the number of transformed ERP customer records.
SELECT COUNT(*) AS erp_cust_az12_row_count FROM erp_cust_az12;
SET v_load_end_time = NOW();
SELECT
    v_current_step AS table_name,
    v_load_start_time AS load_start_time,
    v_load_end_time AS load_end_time,
    TIMESTAMPDIFF(SECOND, v_load_start_time, v_load_end_time) AS duration_seconds;


-- Reload the Silver ERP location table from the Bronze source.
SET v_current_step = 'erp_loc_a101';
SET v_load_start_time = NOW();
SELECT CONCAT('Loading table: ', v_current_step) AS status;
TRUNCATE TABLE erp_loc_a101;

INSERT INTO erp_loc_a101 (
    cid,
    cntry
)
SELECT
    -- Remove hyphens so the customer ID matches the CRM customer key format.
    REPLACE(b.cid, '-', '') AS cid,
    -- Standardize country names and replace missing values.
    CASE
        WHEN TRIM(REPLACE(b.cntry, '\r', '')) = 'DE' THEN 'Germany'
        WHEN TRIM(REPLACE(b.cntry, '\r', '')) IN ('US', 'USA') THEN 'United States'
        WHEN TRIM(b.cntry) = '' OR b.cntry IS NULL THEN 'n/a'
        ELSE TRIM(b.cntry)
    END AS cntry
FROM bronze.erp_loc_a101 AS b;

-- Verify the number of transformed ERP location records.
SELECT COUNT(*) AS erp_loc_a101_row_count FROM erp_loc_a101;
SET v_load_end_time = NOW();
SELECT
    v_current_step AS table_name,
    v_load_start_time AS load_start_time,
    v_load_end_time AS load_end_time,
    TIMESTAMPDIFF(SECOND, v_load_start_time, v_load_end_time) AS duration_seconds;


-- Reload the Silver ERP product-category table from the Bronze source.
SET v_current_step = 'erp_px_cat_g1v2';
SET v_load_start_time = NOW();
SELECT CONCAT('Loading table: ', v_current_step) AS status;
TRUNCATE TABLE erp_px_cat_g1v2;

INSERT INTO erp_px_cat_g1v2 (
    id,
    cat,
    subcat,
    maintenance
)
SELECT
    b.id,
    b.cat,
    b.subcat,
    -- Remove carriage-return characters from the source value.
    REPLACE(b.maintenance, '\r', '') AS maintenance
FROM bronze.erp_px_cat_g1v2 AS b;

-- Verify the number of transformed ERP product-category records.
SELECT COUNT(*) AS erp_px_cat_g1v2_row_count FROM erp_px_cat_g1v2;
SET v_load_end_time = NOW();
SELECT
    v_current_step AS table_name,
    v_load_start_time AS load_start_time,
    v_load_end_time AS load_end_time,
    TIMESTAMPDIFF(SECOND, v_load_start_time, v_load_end_time) AS duration_seconds;

    SET v_batch_end_time = NOW();

    SELECT '=============================================' AS status;
    SELECT 'Silver layer load completed' AS status;
    SELECT CONCAT('Batch ended: ', v_batch_end_time) AS status;
    SELECT
        v_batch_start_time AS batch_start_time,
        v_batch_end_time AS batch_end_time,
        TIMESTAMPDIFF(SECOND, v_batch_start_time, v_batch_end_time) AS batch_duration_seconds;
    SELECT '=============================================' AS status;
END //

DELIMITER ;

CALL usp_load_silver();
