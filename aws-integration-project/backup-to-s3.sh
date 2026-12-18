#!/bin/bash
if [ -z "$1" ]; then
  echo "Usage: $0 <bucket-name>" >&2
  exit 1
fi

BUCKET="$1"
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
FILE="/tmp/site-backup-${TIMESTAMP}.tar.gz"

if ! tar -czf "$FILE" -C /data site; then
  echo "Error: could not create archive" >&2
  exit 1
fi

if ! aws s3 cp "$FILE" "s3://${BUCKET}/backups/"; then
  echo "Error: upload failed" >&2
  rm -f "$FILE"
  exit 1
fi

rm -f "$FILE"
echo "Backup done: s3://${BUCKET}/backups/$(basename "$FILE")"
