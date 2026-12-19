#!/usr/bin/env bash
set -euo pipefail

MC_DIR="$HOME/minecraft"
SERVICE="minecraft"
BACKUP_DIR="$HOME/minecraft-backups"
KEEP=2
UA='Mozilla/5.0 (X11; Linux x86_64; rv:128.0) Gecko/20100101 Firefox/128.0'

cd "$MC_DIR"

URL=$(curl -fsSL --max-time 30 -A "$UA" "https://net-secondary.web.minecraft-services.net/api/v1.0/download/links" | python3 -c '
import json, sys
for l in json.load(sys.stdin)["result"]["links"]:
    if l["downloadType"] == "serverBedrockLinux":
        print(l["downloadUrl"]); break
')
[ -n "$URL" ] || { echo "$(date) gagal ambil URL"; exit 1; }

LATEST=$(basename "$URL" .zip)
CURRENT=$(cat .bds_version 2>/dev/null || true)
if [ "$LATEST" = "$CURRENT" ]; then
  echo "$(date) sudah terbaru ($CURRENT)"; exit 0
fi
echo "$(date) update: ${CURRENT:-?} -> $LATEST"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
ok=0
for i in 1 2 3 4 5; do
  if curl -fSL --http1.1 -C - -A "$UA" -H 'Accept-Language: en-US,en;q=0.9' \
       --connect-timeout 20 --speed-limit 20000 --speed-time 30 \
       -o "$TMP/bds.zip" "$URL"; then ok=1; break; fi
  echo "$(date) download gagal (percobaan $i/5), ulangi 10 detik lagi..."
  sleep 10
done
[ "$ok" = 1 ] || { echo "$(date) download gagal total, server tidak diubah"; rm -rf "$TMP"; exit 1; }
unzip -tq "$TMP/bds.zip" > /dev/null          # pastikan zip tidak rusak

mkdir -p "$BACKUP_DIR"
sudo systemctl stop "$SERVICE"
trap 'rm -rf "$TMP"; sudo systemctl start "$SERVICE" || true' EXIT   # server pasti dinyalakan lagi

tar czf "$BACKUP_DIR/mc-$(date +%F).tar.gz" \
  worlds server.properties allowlist.json permissions.json

unzip -qo "$TMP/bds.zip" -x server.properties allowlist.json permissions.json 'config/*'
chmod +x bedrock_server
echo "$LATEST" > .bds_version

ls -1t "$BACKUP_DIR"/mc-*.tar.gz | tail -n +$((KEEP+1)) | xargs -r rm --
echo "$(date) selesai"
