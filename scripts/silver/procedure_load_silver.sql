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

-- Truncate & Insert Data to 'silver.crm_prd_info'
TRUNCATE TABLE silver.crm_prd_info;
GO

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
GO