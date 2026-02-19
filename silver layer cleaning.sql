DROP TABLE IF EXISTS silver.crm_sales_details;
CREATE TABLE silver.crm_sales_details (
    sls_ord_num        VARCHAR(50),
    sls_prd_key        VARCHAR(50),
    sls_cust_id        INT,
    sls_order_dt       DATE,
    sls_ship_dt        DATE,
    sls_due_dt         DATE,
    corrected_sls_sales DECIMAL(18,2),
    corrected_sls_price DECIMAL(18,2),
    sls_quantity       INT
);

INSERT INTO silver.crm_sales_details
(
sls_ord_num,
 sls_prd_key,
 sls_cust_id,
 sls_order_dt,
 sls_ship_dt,
 sls_due_dt,
 corrected_sls_sales,
 corrected_sls_price,
 sls_quantity
)
SELECT DISTINCT
    b.sls_ord_num, 
    b.sls_prd_key,
    b.sls_cust_id,

    /* Date Cleaning */
    CASE 
        WHEN b.sls_order_dt = 0 
             OR LENGTH(b.sls_order_dt) != 8
        THEN NULL
        ELSE STR_TO_DATE(b.sls_order_dt, '%Y%m%d')
    END AS sls_order_dt,

    b.sls_ship_dt,
    b.sls_due_dt,

    /* Corrected Sales */
    CASE 
        WHEN b.sls_sales IS NULL 
             OR b.sls_sales <= 0
             OR b.sls_sales != b.sls_quantity * ABS(b.sls_price)
        THEN b.sls_quantity * ABS(b.sls_price)
        ELSE b.sls_sales
    END AS corrected_sls_sales,

    /* Corrected Price */
    CASE 
        WHEN b.sls_price IS NULL 
             OR b.sls_price <= 0
        THEN (b.sls_quantity * ABS(b.sls_price)) 
             / NULLIF(b.sls_quantity, 0)
        ELSE b.sls_price
    END AS corrected_sls_price,

    b.sls_quantity

FROM bronze.crm_sales_details b

/* Exclude products not in silver */
WHERE b.sls_prd_key NOT IN (
    SELECT prd_key 
    FROM silver.crm_prd_info
)

/* Only problematic records */
AND (
       b.sls_sales != b.sls_quantity * b.sls_price
    OR b.sls_sales IS NULL 
    OR b.sls_quantity IS NULL 
    OR b.sls_price IS NULL
    OR b.sls_sales <= 0 
    OR b.sls_quantity <= 0 
    OR b.sls_price <= 0
);

-- silver cleaning of erp cust az12
USE bronze;

truncate TABLE silver.erp_cust_az12;

INSERT INTO silver.erp_cust_az12
SELECT 
CASE WHEN cid LIKE 'NAS%' THEN SUBSTRING(cid,4,LENGTH(cid))
ELSE cid
END AS cid,
CASE WHEN bdate > CURRENT_DATE THEN NULL 
ELSE bdate
END bdate,
CASE
 WHEN UPPER(TRIM(gen)) IN ('F','Female') THEN 'Female'
 WHEN UPPER(TRIM(gen)) IN ('M','Male') THEN 'Male'
ELSE 'n/a'
END AS gen
FROM bronze.erp_cust_az12;

SELECT DISTINCT bdate
FROM bronze.erp_cust_az12
WHERE bdate < '1924-01-01' OR bdate > current_date();


-- erp layer loc cleaning
SELECT 
REPLACE(cid,'-','') AS cid,
CASE WHEN TRIM(cntry) = 'DE' THEN 'Germany'
WHEN TRIM(cntry) IN ('US','USA') THEN 'United States'
WHEN TRIM(cntry) = ''  OR cntry IS NULL THEN 'n/a'
ELSE TRIM(cntry)
END cntry
FROM bronze.erp_loc_a101;

-- last layer for cleaning in silver
SELECT 
id,
cat,
subcat,
maintenance
FROM bronze.erp_px_cat_g1v2;

SELECT  *
FROM bronze.erp_px_cat_g1v2
WHERE cat != TRIM(cat);