#!/usr/bin/env bash
# Для выделенного учебного кластера. Работает только с новыми базами.
set -euo pipefail
cd "$(dirname "$0")"
export PGDATABASE="shop_lab_$$"
stage="${PGDATABASE}_stage"
tmp=$(mktemp -d)
createdb "$PGDATABASE"
trap 'dropdb --if-exists "$PGDATABASE"; rm -rf "$tmp"' EXIT
createdb "$stage"
trap 'dropdb --if-exists "$stage"; dropdb --if-exists "$PGDATABASE"; rm -rf "$tmp"' EXIT
psql -X -v ON_ERROR_STOP=1 -f shop.sql
pg_dump -Fp -f "$tmp/shop.sql"
pg_dump -Fc -Z9 -f "$tmp/shop.dump"
pg_dump --schema-only -f "$tmp/schema.sql"
wc -c "$tmp"/shop.*
pg_restore -l "$tmp/shop.dump"
pg_restore --exit-on-error -d "$stage" "$tmp/shop.dump"
psql -X -v ON_ERROR_STOP=1 -c 'DROP TABLE orders; DELETE FROM products WHERE id=2; UPDATE products SET price=76000 WHERE id=1'
# Загружаем только пропущенную запись. Изменение цены после бэкапа сохраняется.
psql -X -d "$stage" -c 'COPY (SELECT * FROM products WHERE id=2) TO STDOUT' |
  psql -X -v ON_ERROR_STOP=1 -c 'COPY products FROM STDIN'
pg_restore -l "$tmp/shop.dump" | awk '/ TABLE public orders | TABLE DATA public orders | CONSTRAINT public orders | FK CONSTRAINT public orders /' >"$tmp/orders.list"
pg_restore --exit-on-error -L "$tmp/orders.list" -d "$PGDATABASE" "$tmp/shop.dump"
actual=$(psql -XAt -c 'SELECT (SELECT count(*) FROM products),(SELECT count(*) FROM orders),(SELECT price FROM products WHERE id=1)')
[[ "$actual" == '4|3|76000.00' ]]
echo "Восстановление: $actual"
