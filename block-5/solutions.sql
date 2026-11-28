USE AdventureWorks2014;
GO
-- 01. Заказы по территориям
SELECT t.Name AS TerritoryName, COUNT(h.SalesOrderID) AS OrderCount,
       AVG(h.TotalDue) AS AverageOrderAmount
FROM Sales.SalesTerritory AS t
LEFT JOIN Sales.SalesOrderHeader AS h ON h.TerritoryID = t.TerritoryID
GROUP BY t.TerritoryID, t.Name
ORDER BY AverageOrderAmount DESC, t.Name;
GO
-- 02. Цены поставщиков
SELECT p.Name AS ProductName, v.Name AS VendorName, pv.StandardPrice
FROM Production.Product AS p
INNER JOIN Purchasing.ProductVendor AS pv ON pv.ProductID = p.ProductID
INNER JOIN Purchasing.Vendor AS v ON v.BusinessEntityID = pv.BusinessEntityID
ORDER BY v.Name, p.Name;
GO
-- 03. Домашние адреса клиентов
SELECT CONCAT_WS(' ', p.FirstName, p.MiddleName, p.LastName) AS CustomerName,
       a.AddressLine1, a.AddressLine2, a.City, a.StateProvinceID, a.PostalCode,
       t.Name AS AddressType
FROM Sales.Customer AS c
JOIN Person.Person AS p ON p.BusinessEntityID = c.PersonID
JOIN Person.BusinessEntityAddress AS b ON b.BusinessEntityID = p.BusinessEntityID
JOIN Person.Address AS a ON a.AddressID = b.AddressID
JOIN Person.AddressType AS t ON t.AddressTypeID = b.AddressTypeID
WHERE t.Name = 'Home'
ORDER BY c.CustomerID, a.AddressID;
GO
-- 04. Текущие сотрудники и их последняя часовая ставка
SELECT d.Name AS DepartmentName, COUNT(h.BusinessEntityID) AS Employees,
       AVG(pay.Rate) AS AverageHourlyRate
FROM HumanResources.Department AS d
LEFT JOIN HumanResources.EmployeeDepartmentHistory AS h
  ON h.DepartmentID = d.DepartmentID AND h.EndDate IS NULL
OUTER APPLY (
    SELECT TOP (1) ph.Rate
    FROM HumanResources.EmployeePayHistory AS ph
    WHERE ph.BusinessEntityID = h.BusinessEntityID
    ORDER BY ph.RateChangeDate DESC
) AS pay
GROUP BY d.DepartmentID, d.Name
ORDER BY d.Name;
GO
-- 05. Товары со средним рейтингом выше трёх
SELECT p.Name, AVG(CAST(r.Rating AS decimal(5,2))) AS AverageRating,
       COUNT(*) AS ReviewCount
FROM Production.Product AS p
JOIN Production.ProductReview AS r ON r.ProductID = p.ProductID
GROUP BY p.ProductID, p.Name
HAVING AVG(CAST(r.Rating AS decimal(5,2))) > 3
ORDER BY AverageRating DESC, p.Name;
GO
-- 06. Текущая цена и все периоды действия исторических цен
SELECT COALESCE(p.ProductID, h.ProductID) AS ProductID, p.Name,
       p.ListPrice AS CurrentPrice, h.ListPrice AS HistoricalPrice,
       h.StartDate, h.EndDate
FROM Production.Product AS p
FULL OUTER JOIN Production.ProductListPriceHistory AS h ON h.ProductID = p.ProductID
ORDER BY ProductID, h.StartDate;
GO
-- 07. Заказы клиентов в обратном хронологическом порядке
SELECT CONCAT_WS(' ', p.FirstName, p.MiddleName, p.LastName) AS CustomerName,
       h.SalesOrderNumber, h.OrderDate
FROM Sales.Customer AS c
JOIN Person.Person AS p ON p.BusinessEntityID = c.PersonID
JOIN Sales.SalesOrderHeader AS h ON h.CustomerID = c.CustomerID
ORDER BY h.OrderDate DESC, h.SalesOrderID DESC;
GO
-- 08. Стоимость проданных позиций по категории с учётом скидок
SELECT c.Name AS CategoryName, COALESCE(SUM(d.LineTotal), 0) AS SalesAmount
FROM Production.ProductCategory AS c
LEFT JOIN Production.ProductSubcategory AS s ON s.ProductCategoryID = c.ProductCategoryID
LEFT JOIN Production.Product AS p ON p.ProductSubcategoryID = s.ProductSubcategoryID
LEFT JOIN Sales.SalesOrderDetail AS d ON d.ProductID = p.ProductID
GROUP BY c.ProductCategoryID, c.Name
ORDER BY SalesAmount DESC, c.Name;
GO
-- 09. Клиенты хотя бы с одним заказом дороже среднего заказа
SELECT DISTINCT c.CustomerID,
       CONCAT_WS(' ', p.FirstName, p.MiddleName, p.LastName) AS CustomerName
FROM Sales.Customer AS c
JOIN Person.Person AS p ON p.BusinessEntityID = c.PersonID
JOIN Sales.SalesOrderHeader AS h ON h.CustomerID = c.CustomerID
WHERE h.TotalDue > (SELECT AVG(TotalDue) FROM Sales.SalesOrderHeader)
ORDER BY c.CustomerID;
GO
-- 10. Лидеры категории по количеству единиц, включая равный результат
SELECT c.Name AS CategoryName, best.ProductName, best.UnitsSold
FROM Production.ProductCategory AS c
OUTER APPLY (
    SELECT TOP (1) WITH TIES p.Name AS ProductName,
           COALESCE((SELECT SUM(CONVERT(bigint, d.OrderQty))
                     FROM Sales.SalesOrderDetail AS d
                     WHERE d.ProductID = p.ProductID), 0) AS UnitsSold
    FROM Production.ProductSubcategory AS s
    JOIN Production.Product AS p ON p.ProductSubcategoryID = s.ProductSubcategoryID
    WHERE s.ProductCategoryID = c.ProductCategoryID
    ORDER BY UnitsSold DESC
) AS best
ORDER BY c.Name, best.ProductName;
GO
-- 11. Клиенты с общим адресом. Исключаем повторы связи из-за типа адреса.
SELECT a.AddressID, a.AddressLine1, a.AddressLine2, a.City, a.StateProvinceID,
       a.PostalCode, g.CustomerCount, g.CustomerNames
FROM Person.Address AS a
JOIN (
    SELECT ca.AddressID, COUNT(*) AS CustomerCount,
           STRING_AGG(CAST(ca.FullName AS nvarchar(max)), N', ')
             WITHIN GROUP (ORDER BY ca.CustomerID) AS CustomerNames
    FROM (
        SELECT DISTINCT b.AddressID, c.CustomerID,
               CONCAT_WS(' ', p.FirstName, p.MiddleName, p.LastName) AS FullName
        FROM Sales.Customer AS c
        JOIN Person.Person AS p ON p.BusinessEntityID = c.PersonID
        JOIN Person.BusinessEntityAddress AS b ON b.BusinessEntityID = p.BusinessEntityID
    ) AS ca
    GROUP BY ca.AddressID
    HAVING COUNT(*) > 1
) AS g ON g.AddressID = a.AddressID
ORDER BY g.CustomerCount DESC, a.AddressID;
GO
