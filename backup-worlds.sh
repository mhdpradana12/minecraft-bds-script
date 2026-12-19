#!/usr/bin/env bash
set -euo pipefail

MC_DIR="$HOME/minecraft"
SERVICE="minecraft"
BACKUP_DIR="$HOME/minecraft-backups"
KEEP=3                                  # simpan 3 backup bulanan terakhir

mkdir -p "$BACKUP_DIR"
cd "$MC_DIR"

echo "$(date) backup bulanan mulai"
sudo systemctl stop "$SERVICE"
trap 'sudo systemctl start "$SERVICE" || true' EXIT   # server pasti dinyalakan lagi

tar czf "$BACKUP_DIR/world-$(date +%Y-%m).tar.gz" \
  worlds server.properties allowlist.json permissions.json

ls -1t "$BACKUP_DIR"/world-*.tar.gz | tail -n +$((KEEP+1)) | xargs -r rm --
echo "$(date) backup selesai"
