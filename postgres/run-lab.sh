#!/usr/bin/env bash
# Поднимает отдельный кластер без опубликованных портов, проверяет результаты,
# удаляет только созданный этим запуском контейнер и его анонимный том.
set -euo pipefail
cd "$(dirname "$0")"
name="postgres-practice-$$"
export POSTGRES_PASSWORD
POSTGRES_PASSWORD=$(openssl rand -hex 24)
export PGPASSWORD
PGPASSWORD=$(openssl rand -hex 24)
docker run -d --name "$name" -e POSTGRES_PASSWORD -e POSTGRES_INITDB_ARGS=--auth-host=scram-sha-256 \
    postgres:16-alpine -c archive_mode=on -c 'archive_command=mkdir -p /tmp/lab-wal && (test -f /tmp/lab-wal/%f || cp %p /tmp/lab-wal/%f)' >/dev/null
trap 'docker rm -fv "$name" >/dev/null' EXIT
pg() { docker exec -i -u postgres "$name" "$@"; }
for i in {1..60}; do
    if pg pg_isready -h 127.0.0.1 -q; then break; fi
    sleep 1
done
pg mkdir -p /tmp/lab-wal /tmp/labs
for f in library.sql management.sql security.sql shop.sql backup.sh restore-lab.sh physical.sh; do
    pg sh -c 'cat > "/tmp/labs/$1"' sh "$f" <"$f"
done
pg createdb library_db
psql_lab() { pg psql -X -v ON_ERROR_STOP=1 -d library_db "$@"; }
psql_lab -f /tmp/labs/library.sql -f /tmp/labs/management.sql
docker exec -i -u postgres -e PGPASSWORD "$name" psql -X -d library_db -v ON_ERROR_STOP=1 <<'SQL'
\getenv test_password PGPASSWORD
\i /tmp/labs/security.sql
SQL
pg sh -c 'sed -i "1i host library_db testuser 127.0.0.1/32 scram-sha-256" "$PGDATA/pg_hba.conf"'
psql_lab -c 'SELECT pg_reload_conf()'
user=$(docker exec -e PGPASSWORD "$name" psql -XAt -h 127.0.0.1 -U testuser -d library_db -c 'select current_user')
[[ "$user" == testuser ]]
psql_lab -c 'SET ROLE student_readonly; SELECT * FROM courses'
# Проверка конкретного SQLSTATE защищает от ложного успеха из-за ошибки подключения.
psql_lab <<'SQL'
SET ROLE student_readonly;
DO $$
BEGIN
    BEGIN
        INSERT INTO courses VALUES (2,'Qt');
        RAISE EXCEPTION 'INSERT неожиданно разрешён';
    EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'INSERT запрещён';
    END;
END $$;
SQL
psql_lab -c "BEGIN; SET LOCAL ROLE teacher_full; INSERT INTO courses VALUES (2,'Qt'); ROLLBACK"
visible=$(psql_lab -qAt -c 'SET ROLE employee; SELECT string_agg(username::text, chr(44)) FROM salaries')
[[ "$visible" == employee ]]
pg bash /tmp/labs/restore-lab.sh
pg bash /tmp/labs/physical.sh
docker exec -u postgres -e PGDATABASE=library_db -e BACKUP_DIR=/tmp/backup "$name" bash /tmp/labs/backup.sh
pg sh -c 'touch -t 200001010000 /tmp/backup/library_db_old.dump'
docker exec -u postgres -e PGDATABASE=library_db -e BACKUP_DIR=/tmp/backup "$name" bash /tmp/labs/backup.sh
pg test ! -e /tmp/backup/library_db_old.dump
pg sh -c 'ls -lh /tmp/backup'
psql_lab -c 'SELECT pg_switch_wal()'
for i in {1..30}; do
    if pg sh -c 'ls /tmp/lab-wal/0000* >/dev/null 2>&1'; then break; fi
    sleep 1
done
pg sh -c 'ls -lh /tmp/lab-wal/0000*'
# Устанавливаем расписание исключительно в одноразовом учебном контейнере.
printf '%s\n' '0 3 * * * PGDATABASE=library_db BACKUP_DIR=/tmp/backup /bin/bash /tmp/labs/backup.sh' |
    docker exec -i -u 0 "$name" crontab -u postgres -
docker exec -u 0 "$name" crontab -u postgres -l
echo 'Проверки завершены.'
