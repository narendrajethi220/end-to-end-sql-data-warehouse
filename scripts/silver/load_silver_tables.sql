/*
===============================================================================
Script:     load_silver_tables.sql
Purpose:    Transform CRM customer data from Bronze to Silver.

WARNING:    This script truncates the Silver customer table before loading it.
===============================================================================
*/

USE silver;

-- Reload the Silver customer table from the Bronze source.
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
