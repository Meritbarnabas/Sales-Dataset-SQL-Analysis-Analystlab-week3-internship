select * from [sales data];
-- Check the data types assigned during the import
EXEC sp_help 'sales data';

-- Take a quick look at the top 10 rows to verify alignment
SELECT TOP 10 * FROM [sales data];
-- Strip spaces and fix empty text strings across categorical columns
UPDATE [sales data]
SET 
    STATUS = UPPER(TRIM(STATUS)),
    PRODUCTLINE = TRIM(PRODUCTLINE),
    PRODUCTCODE = UPPER(TRIM(PRODUCTCODE)),
    CUSTOMERNAME = TRIM(CUSTOMERNAME),
    CITY = TRIM(CITY),
    COUNTRY = TRIM(COUNTRY),
    DEALSIZE = UPPER(TRIM(DEALSIZE)),
    CONTACTFIRSTNAME = TRIM(CONTACTFIRSTNAME),
    CONTACTLASTNAME = TRIM(CONTACTLASTNAME);

    -- Convert blank strings into proper SQL NULL values
UPDATE [sales data]
SET 
    ADDRESSLINE2 = CASE WHEN TRIM(ADDRESSLINE2) = '' THEN NULL ELSE TRIM(ADDRESSLINE2) END,
    STATE = CASE WHEN TRIM(STATE) = '' OR STATE = 'NA' THEN NULL ELSE TRIM(STATE) END,
    POSTALCODE = CASE WHEN TRIM(POSTALCODE) = '' THEN NULL ELSE TRIM(POSTALCODE) END;

    -- ==========================================
-- DATA CLEANING & RESTRUCTURING SCRIPT
-- Environment: SQL Server (SSMS)
-- Target Table: sales_data_sample
-- ==========================================

-- STEP 1: VERIFY DUPLICATE ENTRIES (IF ANY)
-- This query counts occurrences of order lines to ensure absolute uniqueness.
-- If the result is empty, it confirms zero duplicate combinations exist.
SELECT 
    ORDERNUMBER, 
    ORDERLINENUMBER, 
    COUNT(*) AS DuplicateCount
FROM [sales data]
GROUP BY ORDERNUMBER, ORDERLINENUMBER
HAVING COUNT(*) > 1;


-- STEP 2: CLEANING MISSING VALUES (NULL REPLACEMENT)
-- We will use the UPDATE statement combined with COALESCE / ISNULL to fill empty fields.

-- Clean ADDRESSLINE2: Replace blank entries or NULLs with 'N/A'
UPDATE [sales data]
SET ADDRESSLINE2 = 'N/A'
WHERE ADDRESSLINE2 IS NULL OR ADDRESSLINE2 = '';

-- Clean STATE: Fill empty state values for records (especially international markets) with 'Unknown'
UPDATE [sales data]
SET STATE = 'Unknown'
WHERE STATE IS NULL OR STATE = '';

-- Clean TERRITORY: Standardize missing classifications to 'Unassigned'
UPDATE [sales data]
SET TERRITORY = 'Unassigned'
WHERE TERRITORY IS NULL OR TERRITORY = '';

-- Clean POSTALCODE: Fill missing values with a standard default 'N/A' 
-- (Note: Missing entries belong to specific US West Coast orders)
UPDATE  [sales data]
SET POSTALCODE = 'N/A'
WHERE POSTALCODE IS NULL OR POSTALCODE = '';


-- STEP 3: SANITY CHECK
-- Run this validation query to confirm that all missing fields have been eliminated.
SELECT 
    SUM(CASE WHEN ADDRESSLINE2 IS NULL THEN 1 ELSE 0 END) AS Missing_Address2,
    SUM(CASE WHEN STATE IS NULL THEN 1 ELSE 0 END) AS Missing_State,
    SUM(CASE WHEN TERRITORY IS NULL THEN 1 ELSE 0 END) AS Missing_Territory,
    SUM(CASE WHEN POSTALCODE IS NULL THEN 1 ELSE 0 END) AS Missing_PostalCode
FROM [sales data];
select * from [sales data];

-- ==========================================
-- WEEK 3: SQL & DATA QUERYING TASK SCRIP
-- Target Table: sales_data_sample
-- ==========================================

-- ------------------------------------------
-- 1. CORE SQL QUERIES (Task Breakdown 2)
-- ------------------------------------------

-- Query 1.1: Basic Filtering and Sorting
-- Inspecting shipped orders for Classic Cars sorted by sales value
SELECT 
    ORDERNUMBER, 
    PRODUCTCODE, 
    QUANTITYORDERED, 
    PRICEEACH, 
    SALES, 
    STATUS
FROM [sales data]
WHERE STATUS = 'Shipped' AND PRODUCTLINE = 'Classic Cars'
ORDER BY SALES DESC;

-- Query 1.2: Aggregations & Grouping with HAVING
-- Finding product lines that have generated more than $500,000 in total sales
SELECT 
    PRODUCTLINE,
    COUNT(DISTINCT ORDERNUMBER) AS UniqueOrdersCount,
    SUM(QUANTITYORDERED) AS TotalQuantitySold,
    AVG(PRICEEACH) AS AveragePriceEach,
    SUM(SALES) AS TotalRevenue
FROM [sales data]
GROUP BY PRODUCTLINE
HAVING SUM(SALES) > 500000
ORDER BY TotalRevenue DESC;


-- ------------------------------------------
-- 2. ADVANCED SQL CONCEPTS (Task Breakdown 3)
-- ------------------------------------------

-- Query 2.1: Inner Join with a Subquery (Derived Table)
-- Finding specific order line items where the sales value is higher than the average sales value for that product line
SELECT 
    s.ORDERNUMBER,
    s.PRODUCTLINE,
    s.PRODUCTCODE,
    s.SALES,
    sub.AvgSalesForProductLine
FROM [sales data] s
INNER JOIN (
    SELECT PRODUCTLINE, AVG(SALES) AS AvgSalesForProductLine
    FROM [sales data]
    GROUP BY PRODUCTLINE
) sub ON s.PRODUCTLINE = sub.PRODUCTLINE
WHERE s.SALES > sub.AvgSalesForProductLine
ORDER BY s.PRODUCTLINE, s.SALES DESC;

-- Query 2.2: Window Function - ROW_NUMBER()
-- Numbering each line item within an order based on the highest sales value
SELECT 
    ORDERNUMBER,
    ORDERLINENUMBER,
    PRODUCTCODE,
    SALES,
    ROW_NUMBER() OVER (PARTITION BY ORDERNUMBER ORDER BY SALES DESC) AS SalesRankWithinOrder
FROM [sales data];

-- Query 2.3: Window Function - RANK() & PARTITION BY
-- Ranking customers within each country by their total spend
WITH CustomerSpend AS (
    SELECT 
        COUNTRY,
        CUSTOMERNAME,
        SUM(SALES) AS TotalSpent
    FROM [sales data]
    GROUP BY COUNTRY, CUSTOMERNAME
)
SELECT 
    COUNTRY,
    CUSTOMERNAME,
    TotalSpent,
    RANK() OVER (PARTITION BY COUNTRY ORDER BY TotalSpent DESC) AS RankWithinCountry
FROM CustomerSpend
ORDER BY COUNTRY, RankWithinCountry;


-- ------------------------------------------
-- 3. BUSINESS PROBLEM SOLVING (Task Breakdown 4)
-- ------------------------------------------

-- Query 3.1: Top-Performing Products & Customers
-- Top 5 customers by revenue
SELECT TOP 5 
    CUSTOMERNAME,
    COUNTRY,
    SUM(SALES) AS TotalCustomerRevenue,
    COUNT(DISTINCT ORDERNUMBER) AS TotalOrders
FROM [sales data]
GROUP BY CUSTOMERNAME, COUNTRY
ORDER BY TotalCustomerRevenue DESC;

-- Query 3.2: Revenue Trends Over Time
-- Monthly revenue trends with Month-over-Month Lead/Lag comparison
SELECT 
    YEAR_ID, 
    MONTH_ID, 
    SUM(SALES) AS MonthlyRevenue,
    LAG(SUM(SALES)) OVER (PARTITION BY YEAR_ID ORDER BY MONTH_ID) AS PreviousMonthRevenue,
    SUM(SALES) - LAG(SUM(SALES)) OVER (PARTITION BY YEAR_ID ORDER BY MONTH_ID) AS MonthOverMonthChange
FROM [sales data]
GROUP BY YEAR_ID, MONTH_ID
ORDER BY YEAR_ID, MONTH_ID;

-- Query 3.3: Customer Purchasing Behavior
-- Analyzing metrics based on deal size
SELECT 
    DEALSIZE,
    COUNT(*) AS OrderLineCount,
    SUM(SALES) AS TotalRevenue,
    AVG(SALES) AS AvgDealValue
FROM [sales data]
GROUP BY DEALSIZE
ORDER BY TotalRevenue DESC;
--Total revenue generated
SELECT SUM(SALES) AS TotalRevenue
FROM [sales data];
--Which countries generated the highest sales revenue?
SELECT COUNTRY,
       SUM(SALES) AS Revenue
FROM [sales data]
GROUP BY COUNTRY
ORDER BY Revenue DESC;
select*from [sales data];
--Who are the top 10 customers by revenue?
SELECT TOP 10
       CUSTOMERNAME,
       SUM(SALES) AS Revenue
FROM [sales data]
GROUP BY CUSTOMERNAME
ORDER BY Revenue DESC;
--Which customers placed the most orders?
SELECT TOP 10
       CUSTOMERNAME,
       COUNT(DISTINCT ORDERNUMBER) AS OrdersPlaced
FROM [sales data]
GROUP BY CUSTOMERNAME
ORDER BY OrdersPlaced DESC;
---Which Product Lines Contribute the Most Sales
SELECT
    ProductLine,
    SUM(Sales) AS TotalRevenue
FROM [sales data]
GROUP BY ProductLine
ORDER BY TotalRevenue DESC;
----Monthly Revenue Trend
SELECT
    YEAR(OrderDate) AS SalesYear,
    MONTH(OrderDate) AS SalesMonth,
    SUM(Sales) AS Revenue
FROM [sales data]
GROUP BY
    YEAR(OrderDate),
    MONTH(OrderDate)
ORDER BY
    SalesYear,
    SalesMonth;
--Which Territories or Regions Perform Best?
    SELECT
    Territory,
    SUM(Sales) AS TotalRevenue
FROM [sales data]
GROUP BY Territory
ORDER BY TotalRevenue DESC;
select*from [sales data];