/*
===============================================================================
Stored Procedure: Load Silver Layer (Bronze -> Silver)
===============================================================================
Script Purpose:
    This stored procedure performs the ETL (Extract, Transform, Load) process to 
    populate the 'silver' schema tables from the 'bronze' schema.
	Actions Performed:
		- Truncates Silver tables.
		- Inserts transformed and cleansed data from Bronze into Silver tables.
		
Parameters:
    None. 
	  This stored procedure does not accept any parameters or return any values.

Usage Example:
    EXEC Silver.load_silver;
===============================================================================
*/

USE DataWarehouse;
GO

CREATE OR ALTER PROCEDURE silver.load_silver AS
BEGIN

	DECLARE @start_time			DATETIME,
			@end_time			DATETIME,
			@silver_start_time	DATETIME,
			@silver_end_time	DATETIME;

	BEGIN TRY

		SET @silver_start_time = GETDATE();
		PRINT '===========================================';
		PRINT 'Loading Silver Layer';
		PRINT '===========================================';

		PRINT '-------------------------------------------';
		PRINT 'Loading CRM Tables from bronze to Silver Layer';
		PRINT '-------------------------------------------';

		SET @start_time = GETDATE();
		-- Truncate & Insert Data to 'silver.crm_cust_info'
		PRINT '>> Truncating Table: silver.crm_cust_info';
		TRUNCATE TABLE silver.crm_cust_info;
	
		PRINT '>> Inserting Data Into: silver.crm_cust_info';
		INSERT INTO silver.crm_cust_info (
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
			cst_key,
			cst_firstname,
			cst_lastname,
			cst_marital_status,
			cst_gndr,
			cst_create_date
		FROM (
			SELECT 
				cst_id,
				cst_key,
				UPPER(left(TRIM(cst_firstname),1)) + LOWER(SUBSTRING(TRIM(cst_firstname),2,LEN(TRIM(cst_firstname)))) AS cst_firstname,
				UPPER(left(TRIM(cst_firstname),1)) + LOWER(SUBSTRING(TRIM(cst_lastname),2,LEN(TRIM(cst_lastname)))) AS cst_lastname,
				CASE
					WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single'
					WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
					ELSE 'n/a'
				END AS cst_marital_status,	-- Normalize marital status values to readable format
				CASE
					WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
					WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
					ELSE 'n/a'				-- Normalize gender values to readable format
				END AS cst_gndr,
				cst_create_date,
				ROW_NUMBER() OVER(PARTITION BY cst_id 
								ORDER BY cst_create_date DESC) AS flag_last		-- Numbering the same customer record by creation date
			FROM bronze.crm_cust_info
			WHERE cst_id is not null
		) AS temp
		WHERE temp.flag_last = 1;	-- Selecting the most recent record per customer
	
		SET @end_time = GETDATE();

		PRINT 'Load Duration: ' + CAST(DATEDIFF(SECOND,@start_time,@end_time) AS NVARCHAR) + ' Seconds';
		PRINT '--------------';

		SET @start_time = GETDATE();
		-- Truncate & Insert Data to 'silver.crm_prd_info'
		PRINT '>> Truncating Table: silver.crm_prd_info';
		TRUNCATE TABLE silver.crm_prd_info;
	
		PRINT '>> Inserting Data Into: silver.crm_prd_info';
		INSERT INTO silver.crm_prd_info (
			prd_id,
			prd_key,
			prd_cat_id,
			prd_nm,
			prd_cost,
			prd_line,
			prd_start_dt,
			prd_end_dt
		)
		SELECT 
			prd_id,
			prd_key,
			prd_cat_id,
			prd_nm,
			prd_cost,
			prd_line,
			prd_start_dt,
			prd_end_dt
		FROM (
			SELECT 
				prd_id,
				SUBSTRING(TRIM(prd_key),7,LEN(TRIM(prd_key))) AS prd_key,		-- Extract Product Key
				REPLACE(SUBSTRING(TRIM(prd_key),1,5),'-','_') AS prd_cat_id,	-- Extract Product Category ID
				TRIM(prd_nm) AS prd_nm,
				ISNULL(prd_cost,0) AS prd_cost,		-- If cost is NULL is converted to 0
				CASE
					WHEN UPPER(TRIM(prd_line)) = 'M' THEN 'Mountain'
					WHEN UPPER(TRIM(prd_line)) = 'R' THEN 'Road'
					WHEN UPPER(TRIM(prd_line)) = 'S' THEN 'Other Sales'
					WHEN UPPER(TRIM(prd_line)) = 'T' THEN 'Touring'
					ELSE 'n/a'
				END AS prd_line,	-- Map Product Line Code to descriptive values
				prd_start_dt,
				DATEADD(DAY,-1,LEAD(prd_start_dt,1) OVER(PARTITION BY prd_key ORDER BY prd_start_dt ASC)) AS prd_end_dt		-- Calculated the end_dt as one day before the start_dt of next date
			FROM bronze.crm_prd_info
		) AS temp;

		SET @end_time = GETDATE();

		PRINT 'Load Duration: ' + CAST(DATEDIFF(SECOND,@start_time,@end_time) AS NVARCHAR) + ' Seconds';
		PRINT '--------------';


		SET @start_time = GETDATE();
		-- Truncate & Insert Data to 'silver.crm_sales_details'
		PRINT '>> Truncating Table: silver.crm_sales_details';
		TRUNCATE TABLE silver.crm_sales_details;
	
		PRINT '>> Inserting Data Into: silver.crm_sales_details';
		INSERT INTO silver.crm_sales_details (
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
			sls_ord_num,
			sls_prd_key,
			sls_cust_id,
			sls_order_dt,
			sls_ship_dt,
			sls_due_dt,
			sls_sales,
			sls_quantity,
			sls_price
		FROM (
			SELECT 
				TRIM(sls_ord_num) AS sls_ord_num,
				TRIM(sls_prd_key) AS sls_prd_key,
				sls_cust_id,
				-- Converting int to Valid DATE Format
				CASE
					WHEN LEN(sls_order_dt) = 8 THEN CAST(CAST(sls_order_dt AS NVARCHAR) AS DATE)
					ELSE NULL
				END AS sls_order_dt,
				CASE
					WHEN LEN(sls_ship_dt) = 8 THEN CAST(CAST(sls_ship_dt AS NVARCHAR) AS DATE)
					ELSE NULL
				END AS sls_ship_dt,
				CASE
					WHEN LEN(sls_due_dt) = 8 THEN CAST(CAST(sls_due_dt AS NVARCHAR) AS DATE)
					ELSE NULL
				END AS sls_due_dt,
				-- Calculating [sls_sales] from [sls_price] & [sls_quantity]
				CASE
					WHEN 
						sls_sales = 0 OR 
						sls_sales IS NULL OR 
						ABS(sls_sales) != ABS(sls_price * sls_quantity)
					THEN ABS(sls_price * sls_quantity)
					ELSE ABS(sls_sales)
				END AS sls_sales,
				-- Calculating [sls_quantity] from [sls_sales] & [sls_price]
				CASE 
					WHEN 
						sls_quantity IS NULL 
					THEN ABS(sls_sales / NULLIF(sls_price,0))
					ELSE ABS(sls_quantity)
				END AS sls_quantity,
				-- Calculating [sls_price] from [sls_sales] & [sls_quantity]
				CASE 
					WHEN	
						sls_price = 0 OR
						sls_price IS NULL
					THEN ABS(sls_sales / NULLIF(sls_quantity,0))
					ELSE ABS(sls_price)
				END AS sls_price
			FROM bronze.crm_sales_details
			WHERE 
				-- Checking 2 NON-NULL Values simultaniously
				(
					(sls_sales IS NOT NULL AND sls_quantity IS NOT NULL) OR
					(sls_sales IS NOT NULL AND sls_price IS NOT NULL) OR
					(sls_quantity IS NOT NULL AND sls_price IS NOT NULL)
				)
		) AS temp;

		SET @end_time = GETDATE();

		PRINT 'Load Duration: ' + CAST(DATEDIFF(SECOND,@start_time,@end_time) AS NVARCHAR) + ' Seconds';
		PRINT '--------------';

		PRINT '-------------------------------------------';
		PRINT 'Loading CRM Tables from bronze to Silver Layer';
		PRINT '-------------------------------------------';
 

		SET @start_time = GETDATE();
		-- Truncate & Insert Data to 'silver.erp_cust_az12'
		PRINT '>> Truncating Table: silver.erp_cust_az12';
		TRUNCATE TABLE silver.erp_cust_az12;
	
		PRINT '>> Inserting Data Into: silver.erp_cust_az12';
		INSERT INTO silver.erp_cust_az12 (
			CID,
			BDATE,
			GEN
		)
		SELECT 
			CID,
			BDATE,
			GEN	
		FROM (
			SELECT 
				-- Removed 'NAS' if present in CID
				CASE 
					WHEN CID LIKE 'NAS%' THEN SUBSTRING(TRIM(CID),4,LEN(TRIM(CID)))
					ELSE TRIM(CID)
				END AS CID
				,
				-- Replace Invalid BDATE -> NULL
				CASE
					WHEN BDATE > GETDATE() THEN NULL
					ELSE BDATE
				END AS BDATE,
				-- Normalized the Gender to [Female,Male,Other and n/a]
				CASE
					WHEN UPPER(TRIM(GEN)) IN ('F','FEMALE') THEN 'Female'
					WHEN UPPER(TRIM(GEN)) IN ('M','MALE') THEN 'Male'
					WHEN UPPER(TRIM(GEN)) IN ('O','OTHER') THEN 'Other'
					ELSE 'n/a'
				END AS GEN
			FROM bronze.erp_cust_az12
		) AS temp;

		SET @end_time = GETDATE();

		PRINT 'Load Duration: ' + CAST(DATEDIFF(SECOND,@start_time,@end_time) AS NVARCHAR) + ' Seconds';
		PRINT '--------------';


		SET @start_time = GETDATE();
		-- Truncate & Insert Data to 'silver.erp_loc_a101'
		PRINT '>> Truncating Table: silver.erp_loc_a101';
		TRUNCATE TABLE silver.erp_loc_a101;
	
		PRINT '>> Inserting Data Into: silver.erp_loc_a101';
		INSERT INTO silver.erp_loc_a101 (
			CID,
			CNTRY
		)
		SELECT 
			CID,
			CNTRY
		FROM (
			SELECT 
				-- Replaced all 'AW-00011000' to 'AW00011000'
				REPLACE(TRIM(CID),'-','') AS CID,
				-- Normalized Country Codes to Country & Handled Missing Values
				CASE
					WHEN UPPER(TRIM(CNTRY)) IN ('DE','GERMANY') THEN 'Germany'
					WHEN UPPER(TRIM(CNTRY)) IN ('USA','US','UNITED STATES') THEN 'United States'
					WHEN UPPER(TRIM(CNTRY)) IN ('AUSTRALIA') THEN 'Australia'
					WHEN UPPER(TRIM(CNTRY)) IN ('UK','UNITED KINGDOM') THEN 'United Kingdom'
					WHEN UPPER(TRIM(CNTRY)) IN ('CANADA') THEN 'Canada'
					WHEN UPPER(TRIM(CNTRY)) IN ('FRANCE') THEN 'France'
					ELSE NULL
				END AS CNTRY
			FROM bronze.erp_loc_a101
		) AS temp;

		SET @end_time = GETDATE();

		PRINT 'Load Duration: ' + CAST(DATEDIFF(SECOND,@start_time,@end_time) AS NVARCHAR) + ' Seconds';
		PRINT '--------------';


		SET @start_time = GETDATE();
		-- Truncate & Insert Data to 'silver.erp_px_cat_g1v2'
		PRINT '>> Truncating Table: silver.erp_px_cat_g1v2';
		TRUNCATE TABLE silver.erp_px_cat_g1v2;
	
		PRINT '>> Inserting Data Into: silver.erp_px_cat_g1v2';
		INSERT INTO silver.erp_px_cat_g1v2 (
			ID,
			CAT,
			SUBCAT,
			MAINTENANCE
		)
		SELECT 
			ID,
			CAT,
			SUBCAT,
			MAINTENANCE	
		FROM (
			SELECT 
				TRIM(ID) AS ID,
				TRIM(CAT) AS CAT,
				TRIM(SUBCAT) AS SUBCAT,
				TRIM(MAINTENANCE) AS MAINTENANCE
			FROM bronze.erp_px_cat_g1v2
		) AS temp;

		SET @end_time = GETDATE();

		PRINT 'Load Duration: ' + CAST(DATEDIFF(SECOND,@start_time,@end_time) AS NVARCHAR) + ' Seconds';
		PRINT '--------------';

		SET @silver_end_time = GETDATE();

		PRINT 'Loading Bronze Layer Completed';
		PRINT '		-Total Load Duration: ' + CAST(DATEDIFF(SECOND,@silver_start_time,@silver_end_time) AS NVARCHAR) + ' Seconds';
		PRINT '--------------------------';

	END TRY

	BEGIN CATCH

		PRINT '===========================================';
		PRINT 'Error Occured During Loading Silver Layer';
		PRINT 'Error Message' + ERROR_MESSAGE();
		PRINT 'Error Message' + CAST(ERROR_NUMBER() AS NVARCHAR);
		PRINT 'Error Message' + CAST(ERROR_STATE() AS NVARCHAR);
		PRINT '===========================================';

	END CATCH
END
GO