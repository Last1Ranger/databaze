-- Раздел 3. Транзакция, DDL, DML и запросы к JSONB.
BEGIN;
CREATE TEMP TABLE students (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, profile jsonb NOT NULL);
INSERT INTO students(profile) VALUES ('{"name":"Анна","skills":["SQL","Qt"]}'),('{"name":"Иван"}');
UPDATE students SET profile = jsonb_set(profile,'{course}','2') WHERE profile->>'name'='Анна';
SAVEPOINT before_delete;
DELETE FROM students WHERE profile ? 'skills';
ROLLBACK TO before_delete;
SELECT profile->>'name' AS student, profile->'skills' AS skills FROM students WHERE profile ? 'skills';
COMMIT;
