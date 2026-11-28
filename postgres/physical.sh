#!/usr/bin/env bash
# Выполнять от системного пользователя postgres. Нужны работающий источник,
# доступ для репликации и локальные бинарные файлы той же версии.
set -euo pipefail
base=$(mktemp -d)
trap 'if [[ -f "$base/data/postmaster.pid" ]]; then pg_ctl -D "$base/data" -m fast stop; fi; rm -rf "$base"' EXIT
pg_basebackup -D "$base/data" -X stream -c fast
pg_verifybackup "$base/data"
pg_ctl -D "$base/data" -o "-c listen_addresses='' -k $base -p 55434 -c archive_mode=off" -w start
psql -h "$base" -p 55434 -d library_db -At -c 'SELECT count(*) AS restored_books FROM books'
pg_ctl -D "$base/data" -m fast -w stop
