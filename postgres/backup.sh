#!/usr/bin/env bash
set -euo pipefail
umask 077
: "${PGDATABASE:?Укажите базу в PGDATABASE}" "${BACKUP_DIR:?Укажите каталог архива}"
[[ "$PGDATABASE" =~ ^[a-zA-Z0-9_]+$ ]] || exit 2
mkdir -p "$BACKUP_DIR"
tmp=$(mktemp "$BACKUP_DIR/.pending.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
pg_dump --format=custom --file="$tmp"
pg_restore --list "$tmp" >/dev/null
mv "$tmp" "$BACKUP_DIR/${PGDATABASE}_$(date -u +%Y-%m-%dT%H%M%S)_${tmp##*.}.dump"
find "$BACKUP_DIR" -maxdepth 1 -type f -name "${PGDATABASE}_*.dump" -mmin +20160 -delete
