#!/usr/bin/env bash
# Instalasi awal Minecraft Bedrock Dedicated Server (BDS).
# Jalankan sebagai user biasa (bukan root); butuh sudo. Asumsi: Debian/Ubuntu (apt), x86_64.
set -euo pipefail

MC_USER="$(id -un)"
MC_DIR="$HOME/minecraft"
SERVICE="minecraft"
BACKUP_DIR="$HOME/minecraft-backups"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UA='Mozilla/5.0 (X11; Linux x86_64; rv:128.0) Gecko/20100101 Firefox/128.0'

# Jadwal cron (menit jam hari bulan hari-minggu) - ubah sesuai selera
CRON_UPDATE="30 4 * * *"     # cek update tiap hari 04:30
CRON_BACKUP="0 4 1 * *"      # backup bulanan tanggal 1 jam 04:00

[ "$(id -u)" -ne 0 ] || { echo "Jalankan sebagai user biasa, bukan root."; exit 1; }
[ "$(uname -m)" = "x86_64" ] || { echo "BDS resmi hanya untuk x86_64 (terdeteksi: $(uname -m))."; exit 1; }
[ -f "$SCRIPT_DIR/update-bds.sh" ] && [ -f "$SCRIPT_DIR/backup-world.sh" ] \
  || { echo "update-bds.sh dan backup-world.sh harus satu folder dengan install-bds.sh."; exit 1; }

echo "[1/5] Pasang dependensi"
sudo apt-get update -qq
sudo apt-get install -y curl python3 unzip tar libcurl4

echo "[2/5] Unduh dan pasang BDS ke $MC_DIR"
mkdir -p "$MC_DIR" "$BACKUP_DIR"
if [ -x "$MC_DIR/bedrock_server" ]; then
  echo "bedrock_server sudah ada, lewati unduhan."
else
  URL=$(curl -fsSL --max-time 30 -A "$UA" "https://net-secondary.web.minecraft-services.net/api/v1.0/download/links" | python3 -c '
import json, sys
for l in json.load(sys.stdin)["result"]["links"]:
    if l["downloadType"] == "serverBedrockLinux":
        print(l["downloadUrl"]); break
')
  [ -n "$URL" ] || { echo "Gagal ambil URL unduhan."; exit 1; }
  TMP=$(mktemp -d)
  trap 'rm -rf "$TMP"' EXIT
  ok=0
  for i in 1 2 3 4 5; do
    if curl -fSL --http1.1 -C - -A "$UA" -H 'Accept-Language: en-US,en;q=0.9' \
         --connect-timeout 20 --speed-limit 20000 --speed-time 30 \
         -o "$TMP/bds.zip" "$URL"; then ok=1; break; fi
    echo "Unduhan gagal (percobaan $i/5), ulangi 10 detik lagi..."
    sleep 10
  done
  [ "$ok" = 1 ] || { echo "Unduhan gagal total."; exit 1; }
  unzip -tq "$TMP/bds.zip" > /dev/null
  unzip -qo "$TMP/bds.zip" -d "$MC_DIR"
  chmod +x "$MC_DIR/bedrock_server"
  basename "$URL" .zip > "$MC_DIR/.bds_version"
fi

echo "[3/5] Buat service systemd: $SERVICE"
sudo tee "/etc/systemd/system/$SERVICE.service" > /dev/null <<EOF
[Unit]
Description=Minecraft Bedrock Server
After=network-online.target
Wants=network-online.target

[Service]
User=$MC_USER
WorkingDirectory=$MC_DIR
Environment=LD_LIBRARY_PATH=.
ExecStart=$MC_DIR/bedrock_server
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload

echo "[4/5] Izinkan start/stop service tanpa password (untuk cron)"
SYSTEMCTL="$(command -v systemctl)"
SUDOERS_TMP=$(mktemp)
echo "$MC_USER ALL=(root) NOPASSWD: $SYSTEMCTL stop $SERVICE, $SYSTEMCTL start $SERVICE" > "$SUDOERS_TMP"
sudo visudo -cf "$SUDOERS_TMP" > /dev/null
sudo install -m 440 -o root -g root "$SUDOERS_TMP" "/etc/sudoers.d/$SERVICE"
rm -f "$SUDOERS_TMP"

echo "[5/5] Pasang cron"
{
  crontab -l 2>/dev/null | grep -vF -e "update-bds.sh" -e "backup-world.sh" || true
  echo "$CRON_UPDATE $SCRIPT_DIR/update-bds.sh >> $HOME/minecraft-update.log 2>&1"
  echo "$CRON_BACKUP $SCRIPT_DIR/backup-world.sh >> $HOME/minecraft-backup.log 2>&1"
} | crontab -

chmod +x "$SCRIPT_DIR/update-bds.sh" "$SCRIPT_DIR/backup-world.sh"
sudo systemctl enable --now "$SERVICE"
echo "Selesai. Cek status: systemctl status $SERVICE"
