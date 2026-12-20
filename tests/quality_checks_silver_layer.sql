/*
===============================================================================
Quality Checks
===============================================================================
Script Purpose:
    This script performs various quality checks for data consistency, accuracy, 
    and standardization across the 'silver' layer. It includes checks for:
    - Null or duplicate primary keys.
    - Unwanted spaces in string fields.
    - Data standardization and consistency.
    - Invalid date ranges and orders.
    - Data consistency between related fields.

Usage Notes:
    - Run these checks after data loading Silver Layer.
    - Investigate and resolve any discrepancies found during the checks.
===============================================================================
*/

USE DataWarehouse;
GO

CREATE OR ALTER PROCEDURE silver.quality_checks_silver_layer AS 
BEGIN

    BEGIN TRY
        DECLARE @error_mesg NVARCHAR(MAX) = '';

        -- ====================================================================
        -- Checking 'silver.crm_cust_info'
        -- ====================================================================

        -- Check for NULLs or Duplicates in Primary Key
        -- Expectation: No Results

        IF EXISTS (
            SELECT 
                1
            FROM silver.crm_cust_info
            GROUP BY cst_id
            HAVING COUNT(*) > 1 OR cst_id IS NULL
        )
            SET @error_mesg += '[FAIL] NULLs or Duplicates in Primary Key of [silver.crm_cust_info]' + CHAR(13) + CHAR(10);

        -- Check for Unwanted Spaces
        -- Expectation: No Results
        IF EXISTS (
            SELECT 
                1
            FROM silver.crm_cust_info
            WHERE cst_key != TRIM(cst_key)
        )
            SET @error_mesg += '[FAIL] Unwanted Spaces in cst_key of [silver.crm_cust_info]' + CHAR(13) + CHAR(10);

        -- Data Standardization & Consistency
        IF EXISTS(
            SELECT 
                1
            FROM silver.crm_cust_info
            WHERE cst_marital_status NOT IN ('Single','Married') OR
                cst_marital_status IS NULL
        )
            SET @error_mesg += '[FAIL] Data Standardization & Consistency in cst_marital_status of [silver.crm_cust_info]' + CHAR(13) + CHAR(10);

        -- ====================================================================
        -- Checking 'silver.crm_prd_info'
        -- ====================================================================

        -- Check for NULLs or Duplicates in Primary Key
        -- Expectation: No Results

        IF EXISTS (
            SELECT 
                1
            FROM silver.crm_prd_info
            GROUP BY prd_id
            HAVING COUNT(*) > 1 OR prd_id IS NULL
        )
            SET @error_mesg += '[FAIL] NULLs or Duplicates in Primary Key of [silver.crm_prd_info]' + CHAR(13) + CHAR(10);

        -- Check for Unwanted Spaces
        -- Expectation: No Results

        IF EXISTS (
            SELECT 
                1
            FROM silver.crm_prd_info
            WHERE prd_nm != TRIM(prd_nm)
        )
            SET @error_mesg += '[FAIL] Unwanted Spaces in prd_nm of [silver.crm_prd_info]' + CHAR(13) + CHAR(10);

        -- Check for NULLs or Negative Values in Cost
        -- Expectation: No Results

        IF EXISTS(
            SELECT 
                1
            FROM silver.crm_prd_info
            WHERE prd_cost < 0 OR prd_cost IS NULL
        )
            SET @error_mesg += '[FAIL] NULLs or Negative Values in prd_cost of [silver.crm_prd_info]' + CHAR(13) + CHAR(10);

        -- Data Standardization & Consistency
        IF EXISTS(
            SELECT 
                1
            FROM silver.crm_prd_info
            WHERE prd_line NOT IN ('Mountain','n/a','Other Sales','Road','Touring') OR
                prd_line IS NULL
        )
            SET @error_mesg += '[FAIL] Data Standardization & Consistency in prd_line of [silver.crm_prd_info]' + CHAR(13) + CHAR(10);

        -- Check for Invalid Date Orders (Start Date > End Date)
        -- Expectation: No Results
        IF EXISTS(
            SELECT 
                1
            FROM silver.crm_prd_info
            WHERE prd_start_dt > prd_end_dt
        )
            SET @error_mesg += '[FAIL] Invalid Date Orders (Start Date > End Date) of [silver.crm_prd_info]' + CHAR(13) + CHAR(10);

        -- ====================================================================
        -- Checking 'silver.crm_sales_details'
        -- ====================================================================

        -- Check for Invalid Dates
        -- Expectation: No Invalid Dates
        IF EXISTS (
            SELECT 
                1
            FROM silver.crm_sales_details
            WHERE 
                sls_order_dt IS NULL OR
                sls_ship_st IS NULL OR
                sls_due_dt IS NULL OR
                sls_ship_dt < sls_order_dt OR
                sls_due_dt < sls_order_dt OR
                sls_due_dt < sls_ship_dt
        )
            SET @error_mesg += '[FAIL] Invalid Date (sls_order_dt,sls_ship_dt,sls_due_dt) of [silver.crm_sales_details]' + CHAR(13) + CHAR(10);

        -- Check Data Consistency: Sales = Quantity * Price
        -- Expectation: No Results
        IF EXISTS (
            SELECT 
                1
            FROM silver.crm_sales_details
            WHERE
                sls_sales != (sls_quantity * sls_price)
        )
            SET @error_mesg += '[FAIL] Data Consistency: Sales = Quantity * Price of [silver.crm_sales_details]' + CHAR(13) + CHAR(10);

        -- ====================================================================
        -- Checking 'silver.erp_cust_az12'
        -- ====================================================================

        -- Identify Out-of-Range Dates
        -- Expectation: Birthdates greater than Today
        IF EXISTS (
            SELECT 
                1
            FROM silver.erp_cust_az12
            WHERE
                BDATE > GETDATE()
        ) 
            SET @error_mesg += '[FAIL] Future BDATES of [silver.erp_cust_az12]' + CHAR(13) + CHAR(10);

        -- Data Standardization & Consistency
        IF EXISTS (
            SELECT
                1
            FROM silver.erp_cust_az12
            WHERE GEN NOT IN ('n/a','Male','Female') OR
                GEN IS NULL
        ) 
            SET @error_mesg += '[FAIL] Data Standardization & Consistency in GEN of [silver.erp_cust_az12]' + CHAR(13) + CHAR(10);

        -- ====================================================================
        -- Checking 'silver.erp_loc_a101'
        -- ====================================================================

        -- Data Standardization & Consistency
        IF EXISTS (
            SELECT
                1
            FROM silver.erp_loc_a101
            WHERE 
                CNTRY NOT IN ('Germany','United States','Australia','United Kingdom','Canada','France') AND
                CNTRY IS NOT NULL
        ) 
            SET @error_mesg += '[FAIL] Data Standardization & Consistency in CNTRY of [silver.erp_loc_a101]' + CHAR(13) + CHAR(10);

        -- ====================================================================
        -- Checking 'silver.erp_px_cat_g1v2'
        -- ====================================================================

        -- Check for Unwanted Spaces
        -- Expectation: No Results
        IF EXISTS (
            SELECT
                1
            FROM silver.erp_px_cat_g1v2
            WHERE CAT != TRIM(CAT)
        ) 
            SET @error_mesg += '[FAIL] Unwanted Spaces in CAT of [silver.erp_px_cat_g1v2]' + CHAR(13) + CHAR(10);

        -- Data Standardization & Consistency
        IF EXISTS (
            SELECT
                1
            FROM silver.erp_px_cat_g1v2
            WHERE MAINTENANCE NOT IN ('No','Yes') OR
                MAINTENANCE IS NULL
        ) 
            SET @error_mesg += '[FAIL] Standardization & Consistency in MAINTENANCE of [silver.erp_px_cat_g1v2]' + CHAR(13) + CHAR(10);

        IF @error_mesg = ''
            PRINT 'Silver Layer Data is Clean.';
        ELSE
            BEGIN
                PRINT 'Silver Layer Data quality checking Fails:';
                PRINT @error_mesg;
            END
        END TRY

        BEGIN CATCH
            PRINT '===========================================';
		    PRINT 'Error Occured During Quality Checks of Silver Layer';
		    PRINT 'Error Message' + ERROR_MESSAGE();
		    PRINT 'Error Message' + CAST(ERROR_NUMBER() AS NVARCHAR);
		    PRINT 'Error Message' + CAST(ERROR_STATE() AS NVARCHAR);
		    PRINT '===========================================';
        END CATCH
END
GO