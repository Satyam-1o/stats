#!/usr/bin/env bash
#
# Nightly Postgres backup for Umami. Installed to /usr/local/bin/umami-backup.sh
# and run from cron by deploy/bootstrap.sh.
#
# Dumps the database to /var/backups/umami and keeps 30 days of gzip archives.
# To also ship them to S3, set BACKUP_S3="s3://your-bucket/umami" in the
# environment (the instance role must allow s3:PutObject).

set -euo pipefail

DEST="${DEST:-/var/backups/umami}"
KEEP_DAYS="${KEEP_DAYS:-30}"
CONTAINER="${CONTAINER:-umami-db}"

mkdir -p "$DEST"
stamp="$(date +%F-%H%M)"
file="$DEST/umami-$stamp.sql.gz"

docker exec "$CONTAINER" pg_dump -U umami umami | gzip > "$file"
echo "wrote $file ($(du -h "$file" | cut -f1))"

if [[ -n "${BACKUP_S3:-}" ]]; then
	command -v aws >/dev/null 2>&1 && aws s3 cp "$file" "$BACKUP_S3/" || echo "aws cli missing; skipping S3 upload"
fi

find "$DEST" -name 'umami-*.sql.gz' -mtime "+$KEEP_DAYS" -delete
