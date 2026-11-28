CREATE DATABASE QtCatalog;
GO
USE QtCatalog;
GO
CREATE TABLE category (
    id int IDENTITY PRIMARY KEY,
    name nvarchar(80) NOT NULL UNIQUE,
    description nvarchar(200) NOT NULL DEFAULT ''
);
CREATE TABLE product (
    id int IDENTITY PRIMARY KEY,
    name nvarchar(120) NOT NULL,
    catID int NOT NULL REFERENCES category(id),
    price decimal(10,2) NOT NULL CHECK (price >= 0),
    deliveryDate date NOT NULL DEFAULT CAST(GETDATE() AS date),
    imagePath nvarchar(500) NOT NULL DEFAULT ''
);
INSERT INTO category(name, description) VALUES
(N'Фрукты',N'Свежие плоды'),(N'Напитки',N'Безалкогольные напитки'),(N'Крупы',N'Бакалея');
INSERT INTO product(name,catID,price) VALUES
(N'Яблоко',1,90),(N'Груша',1,130),(N'Банан',1,110),(N'Слива',1,150),
(N'Апельсин',1,140),(N'Чай',2,180),(N'Кофе',2,550),(N'Вода',2,50),
(N'Морс',2,95),(N'Сок',2,125),(N'Рис',3,80),(N'Гречка',3,110),
(N'Пшено',3,65),(N'Перловка',3,55),(N'Овсянка',3,85);
GO
