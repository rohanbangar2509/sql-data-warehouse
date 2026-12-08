USE DataWarehouse;
GO

-- Deleting the existing data in the table (silver.crm_cust_info) and inserting fresh data to it.

TRUNCATE TABLE silver.crm_cust_info;
GO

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
GO