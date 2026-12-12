# Troubleshooting

## Notifikasi tidak masuk saat aplikasi ditutup

1. Buka **Setelan → Notifikasi → Cek & tes notifikasi**. Pemeriksaan ini menelusuri
   tiap mata rantai: APK ber-Firebase, izin notifikasi, token HP, service account di
   server, kecocokan proyek, pendaftaran HP, dan hasil kirim terakhir.
2. Tekan **Tes saat aplikasi ditutup**, lalu tutup aplikasi ketika diminta.
3. Di HP Xiaomi/Oppo/Vivo, aktifkan **Autostart** dan atur baterai ke **Tanpa batasan**.
4. Pastikan `google-services.json` berasal dari proyek Firebase yang sama dengan
   `firebase-service-account.json` di server. Ketidakcocokan proyek terlihat di diagnosa.

Tanpa Firebase, notifikasi tetap bisa lewat **ntfy** atau **Telegram** dan notifikasi
lokal saat aplikasi terbuka.

## Alat tidak terdeteksi saat pemasangan

- Pastikan HP terhubung ke Wi-Fi `AkarSiaga-XXXX` (sandi `akarsiaga123`).
- Nyalakan ulang alat; dengar jumlah bip (1× hotspot, 2× router).
- Tahan tombol > 3 detik untuk memaksa mode hotspot.
- Beberapa HP memblokir jaringan tanpa internet; pilih "Tetap terhubung" pada dialog Wi-Fi.

## Alat offline di cloud

- Cek `cloudState` di status: `0` = cloud dimatikan, `1` = tersambung, `2` = gagal.
- Pastikan `V:` (URL + kunci) sudah terisi dan alat berada di mode router (`N:S`).
- Pastikan server dapat diakses dari internet (HTTPS/Cloudflare Tunnel) dan `API_KEY` sama.
- Server menandai alat offline setelah 90 detik tanpa data.

## Build APK gagal di Actions

- Buka log workflow `android.yml` dan cari langkah yang gagal.
- `flutter analyze` tidak mematikan build karena info/warning, tetapi error tetap gagal.
- Bila Firebase aktif, pastikan secret `GOOGLE_SERVICES_JSON` berisi JSON utuh.
- Coba jalankan ulang workflow; cache Flutter kadang perlu di-refresh.

## Firmware gagal compile

- **Sketch too big** → pilih partition scheme **Huge APP (3MB No OTA/1MB SPIFFS)**.
- Pastikan core `esp32:esp32` dan kedua library sudah terpasang.
- Cek pin yang dipakai tidak bentrok dengan pin flash (mis. GPIO6–11).
- Jalankan `sh firmware/tools/check_firmware.sh` untuk menangkap error sintaks dasar.

## Sensor tanah / DHT tidak terbaca

- Lihat flag error di status (bit 0 = sensor tanah, bit 1 = DHT).
- Periksa kabel, ground bersama, dan tegangan 3.3 V.
- Untuk DHT22, pilih tipe sensor di **Setelan → Alarm & sensor**, lalu restart alat.
- Kalibrasi ulang dengan `K:D` (kering) dan `K:W` (basah) dari aplikasi.

## AI tidak menjawab

- Pastikan `GEMINI_API_KEY` terisi di server dan log menampilkan `AI Gemini : aktif`.
- Cek kuota harian (`AI_DAILY_LIMIT`, bawaan 30 per alat per hari).
- Nama model bisa berubah; sesuaikan `GEMINI_MODEL` dengan yang tersedia di AI Studio.

## Deploy server manual gagal

- Pastikan environment `PTERO_URL`, `PTERO_CLIENT_KEY`, dan `PTERO_SERVER_ID` terisi saat menjalankan `scripts/deploy-panel.js`.
- Kunci API Client harus punya izin membaca/menulis file dan restart server.
- Jalankan `cd server && node test/smoke.js` sebelum deploy.

## Data hilang setelah restart server

Server menyimpan ke `data.json` setiap 30 detik dan saat menerima `SIGINT`/`SIGTERM`.
Pada panel, pastikan file `data.json` berada di direktori yang persisten (bukan tmp).
