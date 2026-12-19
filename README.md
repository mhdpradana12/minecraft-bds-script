# Minecraft Bedrock Server Scripts

Tiga script bash untuk memasang dan merawat **Minecraft Bedrock Dedicated Server (BDS)** di Linux: instalasi awal, update otomatis, dan backup bulanan. Server berjalan sebagai service systemd.

## Isi

| File | Fungsi |
|---|---|
| `install-bds.sh` | Instalasi awal: dependensi, unduh BDS, service systemd, aturan sudoers, cron |
| `update-bds.sh` | Cek versi terbaru, backup, lalu update server jika ada versi baru |
| `backup-world.sh` | Backup bulanan world dan file konfigurasi |

## Persyaratan

- Linux **x86_64** (BDS resmi untuk Linux tidak tersedia untuk ARM)
- Ubuntu 22.04 atau lebih baru (yang didukung resmi oleh Mojang). Debian biasanya berjalan juga, tapi tidak didukung. Installer memakai `apt`
- User biasa dengan akses `sudo`
- Dependensi yang dipasang installer: `curl`, `python3`, `unzip`, `tar`, `libcurl4`

## Instalasi

Letakkan ketiga script di satu folder, lalu jalankan installer **sebagai user biasa** (bukan root):

```bash
chmod +x install-bds.sh
./install-bds.sh
```

Installer akan:

1. Memasang dependensi.
2. Mengunduh BDS terbaru ke `~/minecraft` dan mencatat versinya di `.bds_version`.
3. Membuat service systemd `minecraft`.
4. Menambah aturan sudoers yang hanya mengizinkan `systemctl start minecraft` dan `systemctl stop minecraft` tanpa password, supaya script bisa jalan dari cron.
5. Memasang dua entri cron, lalu mengaktifkan dan menjalankan service.

Installer aman dijalankan ulang: unduhan dilewati jika `bedrock_server` sudah ada, dan entri cron lama diganti, bukan digandakan.

> Dengan menjalankan BDS, kamu menyetujui [Minecraft EULA](https://minecraft.net/eula) dan kebijakan privasi Microsoft.

## Jadwal default

| Tugas | Jadwal | Log |
|---|---|---|
| `update-bds.sh` | Setiap hari 04:30 | `~/minecraft-update.log` |
| `backup-world.sh` | Tanggal 1 tiap bulan, 04:00 | `~/minecraft-backup.log` |

Ubah jadwal lewat `crontab -e`, atau ubah variabel `CRON_UPDATE` / `CRON_BACKUP` di `install-bds.sh` sebelum menjalankannya.

## Cara kerja

### update-bds.sh

1. Mengambil tautan unduhan BDS Linux terbaru dari API Minecraft.
2. Membandingkannya dengan `~/minecraft/.bds_version`. Jika sama, selesai tanpa mengubah apa pun.
3. Jika ada versi baru: mengunduh (dengan retry sampai 5 kali) ke folder sementara dan memeriksa zip tidak rusak. Jika unduhan gagal, server **tidak disentuh**.
4. Menghentikan server, membuat backup `mc-YYYY-MM-DD.tar.gz`, lalu mengekstrak versi baru.
5. File `server.properties`, `allowlist.json`, `permissions.json`, dan folder `config/` **tidak ditimpa**.
6. Server dinyalakan lagi apa pun hasilnya. Backup lama dipangkas, menyisakan **2** terakhir.

### backup-world.sh

Menghentikan server, membuat `world-YYYY-MM.tar.gz`, lalu menyalakan server lagi (apa pun hasilnya). Backup lama dipangkas, menyisakan **3** terakhir.

### Isi backup

Kedua jenis backup berisi `worlds/`, `server.properties`, `allowlist.json`, dan `permissions.json`. Semuanya disimpan di `~/minecraft-backups/`.

## Menjalankan manual

```bash
~/path/ke/update-bds.sh        # cek dan update sekarang
~/path/ke/backup-world.sh      # backup sekarang
```

## Restore backup

```bash
sudo systemctl stop minecraft
cd ~/minecraft
tar xzf ~/minecraft-backups/world-2026-12.tar.gz    # ganti dengan nama file backup
sudo systemctl start minecraft
```

## Perintah berguna

```bash
systemctl status minecraft          # status server
journalctl -u minecraft -f          # log server langsung
sudo systemctl restart minecraft    # restart manual (butuh password sudo)
cat ~/minecraft/.bds_version        # versi terpasang
```

## Catatan

- Server berhenti sebentar setiap kali backup atau update berjalan. Pilih jam saat pemain sepi.
- Sebagai data yang tersimpan hanya satu salinan per periode, sebaiknya salin `~/minecraft-backups/` secara berkala ke disk atau perangkat lain.
- Port bawaan BDS: `19132/udp` (IPv4). Buka di firewall/router jika server diakses dari luar.
