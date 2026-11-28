# Практические работы по базам данных

| Комплект | Что открыть | Результат |
|---|---|---|
| AdventureWorks2014, блок 5 | [Лист опроса](block-5/Лист%20опроса.docx) · [11 запросов](block-5/solutions.sql) | Код, число строк и пример результата для каждого непустого набора |
| Создание приложений БД на C++ | [Каталог товаров](qt-catalog/README.md) | Проект Qt Widgets и SQL Server для лабораторных 1–5 |
| Основы управления данными с PostgreSQL | [Порядок запуска и результаты](postgres/README.md) | SQL, роли и RLS, резервные копии и приложение «Библиотека» на C# |

Для первого комплекта восстановите [официальную резервную копию AdventureWorks2014](https://github.com/microsoft/sql-server-samples/releases/download/adventureworks/AdventureWorks2014.bak) под именем AdventureWorks2014 и выполните solutions.sql в SSMS или sqlcmd. Нужен SQL Server 2017 или новее для STRING_AGG и CONCAT_WS. При проверке использовался SQL Server 2022 и клиент sqlcmd. В задании 4 средняя зарплата выражена в единицах часовой ставки Rate. В задании 8 LineTotal включает скидку на позицию. В задании 11 общность адреса определяется по ссылке на одну запись Person.Address.
