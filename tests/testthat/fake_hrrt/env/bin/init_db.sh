#!/usr/bin/env bash
# A stand-in for HRRT's init_db.sh: "downloads" the database into data/.
set -e
touch data/human_filter.db.20250916v2
ln -sf human_filter.db.20250916v2 data/human_filter.db
echo "Successfully installed human_filter.db.20250916v2."
