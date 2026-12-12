#!/usr/bin/env bash
# =====================================================================
# backup_restore.sh  -  Lab 17 (backup and restore)
# Usage:  ./scripts/backup_restore.sh gfr_dwh
# Creates a full backup, a schema-only backup, and restores the full
# backup into a fresh database to prove the backup is usable.
# =====================================================================
set -euo pipefail

DB="${1:-gfr_dwh}"
STAMP="$(date +%Y%m%d_%H%M)"
OUT="backups"
mkdir -p "$OUT"

echo "1) Full backup (custom format, compressed): $OUT/${DB}_${STAMP}.dump"
pg_dump -d "$DB" -Fc -f "$OUT/${DB}_${STAMP}.dump"

echo "2) Schema-only backup (plain SQL, readable): $OUT/${DB}_${STAMP}_schema.sql"
pg_dump -d "$DB" --schema-only -f "$OUT/${DB}_${STAMP}_schema.sql"

echo "3) Restore test into ${DB}_restore_test"
dropdb --if-exists "${DB}_restore_test"
createdb "${DB}_restore_test"
pg_restore -d "${DB}_restore_test" --no-owner "$OUT/${DB}_${STAMP}.dump"

echo "4) Compare row counts: original vs restored"
for t in bl_3nf.ce_sales bl_dm.fct_sales_dd bl_dm.dim_customers; do
  a=$(psql -d "$DB" -Atc "SELECT COUNT(*) FROM $t")
  b=$(psql -d "${DB}_restore_test" -Atc "SELECT COUNT(*) FROM $t")
  echo "   $t: $a -> $b"
done

echo "Done. Drop the test copy with: dropdb ${DB}_restore_test"
