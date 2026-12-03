/*
====================================================
Create Database and Schemas
====================================================

Script Purpose:
This script creates a new database named 'DataWarehouse' after checking if it already exists.
If the database exists, it is dropped and recreated. Additionally, the script sets up three schemas
within the database: 'bronze', 'silver', and 'gold'.

WARNING:

Running this script will drop the entire 'DataWarehouse' database if it exists.
All data in the database will be permanently deleted. Proceed with caution
and ensure you have proper backups before running this script.

*/


-- Switch to master
USE master;
GO

-- Check if Database 'DataWarehouse' is EXISTS force all the users to disconnect & drop the old database
IF EXISTS(SELECT 1 FROM sys.sysdatabases WHERE NAME = 'DataWarehouse')
BEGIN
	ALTER DATABASE DataWarehouse SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
	DROP DATABASE DataWarehouse;
END
GO

-- Create Database 'DataWarehouse'
CREATE DATABASE DataWarehouse;
GO

-- Switch to 'DataWarehouse'
USE DataWarehouse;
GO

-- Create Schema for each layer (Bronze, Silver & Gold)

-- Bronze Schema
CREATE SCHEMA bronze;
GO

-- Silver Schema
CREATE SCHEMA silver;
GO

-- Gold Schema
CREATE SCHEMA gold;
GO
