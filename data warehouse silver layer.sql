TRUNCATE TABLE silver.crm_cust_info;

INSERT INTO  silver.crm_cust_info(
cst_id , 
cst_key ,
cst_firstname ,
 cst_lastname ,
 cst_marital_status ,
 cst_gndr ,
 cst_create_date 
)
SELECT  cst_id,
cst_key,TRIM(cst_firstname) AS cst_firstname,
TRIM(cst_lastname) AS cst_lastname,
CASE WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single'
WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
ELSE 'n/a'
END cst_marital_statuss,
CASE WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
ELSE 'n/a'
END cst_gndr,
cst_create_date
FROM(
SELECT *,
ROW_NUMBER() OVER (PARTITION BY cst_id ORDER BY
 cst_create_date DESC) as flag_last
FROM bronze.crm_cust_info
WHERE cst_id IS NOT NULL
)t  WHERE flag_last = 1 ;


-- Removed unwanted spaces
SELECT * FROM silver.crm_cust_info;

-- silver cleaning of crm_prd_info
TRUNCATE TABLE  silver.crm_prd_info;

INSERT INTO silver.crm_prd_info(
prd_id ,
cat_id ,
 prd_key ,
 prd_nm ,
 prd_cost ,
 prd_line ,
 prd_start_dt, 
 prd_end_dt 
)
SELECT prd_id , 
REPLACE (SUBSTRING(prd_key,1,5),'-','_') AS cat_id,
SUBSTRING(prd_key,7, LENGTH(prd_key)) AS prd_key,
prd_nm ,
COALESCE(prd_cost,0) AS prd_cost , 
CASE  UPPER(TRIM(prd_line))
WHEN 'M' THEN 'Mountain'
WHEN 'R' THEN 'Road'
WHEN 'S' THEN 'Other Sales '
WHEN 'T' THEN 'Touring'
ELSE 'n/a'
END prd_line,
prd_start_dt , 
prd_end_dt 
FROM bronze.crm_prd_info
 WHERE 
SUBSTRING(prd_key,7, LENGTH(prd_key)) NOT IN 
(SELECT sls_prd_key FROM bronze.crm_sales_details)
;

-- siver layer cleaning of crm_sales_detail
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
-- silver layer of erp_cust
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
-- erp layer loc cleaning
TRUNCATE TABLE silver.erp_loc_a101;
INSERT INTO silver.erp_loc_a101
SELECT 
REPLACE(cid,'-','') AS cid,
CASE WHEN TRIM(cntry) = 'DE' THEN 'Germany'
WHEN TRIM(cntry) IN ('US','USA') THEN 'United States'
WHEN TRIM(cntry) = ''  OR cntry IS NULL THEN 'n/a'
ELSE TRIM(cntry)
END cntry
FROM bronze.erp_loc_a101;

-- erp silver erp_cat_g1v2

truncate TABLE silver.erp_px_cat_g1v2;
INSERT INTO silver.erp_px_cat_g1v2
SELECT 
id,
cat,
subcat,
maintenance
FROM bronze.erp_px_cat_g1v2;

SELECT * FROM silver.erp_px_cat_g1v2;


