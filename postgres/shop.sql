CREATE TABLE categories(id int PRIMARY KEY, name text NOT NULL);
CREATE TABLE products(id int PRIMARY KEY, name text, price numeric(10,2), category_id int REFERENCES categories);
CREATE TABLE orders(id int PRIMARY KEY, product_id int REFERENCES products, quantity int, total_price numeric(12,2));
INSERT INTO categories VALUES (1,'Электроника'),(2,'Одежда'),(3,'Книги');
INSERT INTO products VALUES (1,'Ноутбук',75000,1),(2,'Смартфон',35000,1),(3,'Куртка',5000,2),(4,'PostgreSQL',1200,3);
INSERT INTO orders VALUES (1,1,2,150000),(2,3,1,5000),(3,4,3,3600);
