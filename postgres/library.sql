BEGIN;
CREATE TABLE authors (
 id serial PRIMARY KEY, first_name text NOT NULL, last_name text NOT NULL, birth_year int
);
CREATE TABLE genres (id serial PRIMARY KEY, name text NOT NULL UNIQUE, description text);
CREATE TABLE books (
 id serial PRIMARY KEY, title text NOT NULL CHECK (trim(title) <> ''),
 author_id int NOT NULL REFERENCES authors(id), genre_id int REFERENCES genres(id) ON DELETE SET NULL,
 price numeric(10,2) NOT NULL CHECK (price >= 0), year_published int CHECK (year_published > 0),
 available boolean NOT NULL DEFAULT true, created_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO authors(first_name,last_name,birth_year) VALUES
 ('Фёдор','Достоевский',1821),('Лев','Толстой',1828),('Антон','Чехов',1860);
INSERT INTO genres(name) VALUES ('Роман'),('Рассказ'),('Повесть');
INSERT INTO books(title,author_id,genre_id,price,year_published,available) VALUES
 ('Идиот',1,1,720,1869,true),('Война и мир',2,1,1200,1869,true),
 ('Дама с собачкой',3,2,350,1899,false);
COMMIT;
