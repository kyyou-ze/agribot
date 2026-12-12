<div align="center">

<img src="branding/play_store_512.png" alt="Logo Akar Siaga" width="140">

# Akar Siaga

**Penyiram tanaman otomatis berbasis ESP32 + aplikasi Android, dengan asisten AI dan notifikasi push.**

[![Build APK](https://github.com/kyyou-ze/Akar-Siaga/actions/workflows/android.yml/badge.svg)](https://github.com/kyyou-ze/Akar-Siaga/actions/workflows/android.yml)
[![Build Firmware](https://github.com/kyyou-ze/Akar-Siaga/actions/workflows/firmware.yml/badge.svg)](https://github.com/kyyou-ze/Akar-Siaga/actions/workflows/firmware.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

[Fitur](#fitur) · [Arsitektur](#arsitektur) · [Mulai cepat](#mulai-cepat) · [Dokumentasi](#dokumentasi) · [Pengujian](#pengujian)

</div>

---

Akar Siaga adalah sistem penyiraman tanaman pintar yang menghubungkan **alat (ESP32)**, **server (Node.js)**, dan **aplikasi Android (Flutter)**. Alat dapat dikendalikan dari HP lewat **Wi-Fi lokal tanpa internet** maupun lewat **cloud** dari mana saja. Mode **Otomatis** (bawaan) mencoba Wi-Fi terlebih dahulu, lalu berpindah ke Cloud sendiri bila alat tidak berada di jaringan yang sama.

> Cocok untuk prototipe maupun lomba: satu alat, satu server tanpa dependensi, dan APK yang dibangun otomatis oleh GitHub Actions.

## Fitur

| Kategori | Fitur |
|---|---|
| **Koneksi** | Wi-Fi lokal, cloud, dan mode Otomatis dengan fallback otomatis |
| **Pemasangan** | Pemasangan terpandu lewat hotspot `AkarSiaga-XXXX`, kode sambung, deteksi alat otomatis |
| **Kontrol** | Manual/otomatis, preset tanaman, jadwal 4 slot, batas siram per hari |
| **Monitoring** | Kelembapan tanah, suhu/kelembapan udara, riwayat, grafik, estimasi pemakaian air |
| **Pengaman** | Smart panas, deteksi penyiraman tidak efektif, tangki kosong (float switch), jam larangan |
| **Notifikasi** | Push Firebase, ntfy, Telegram, dan notifikasi lokal + diagnosa push bawaan |
| **AI** | Asisten Gemini dengan konteks sensor & riwayat, saran pengaturan yang dibatasi rentang aman |
| **Antarmuka** | 4 palet warna, mode gelap, splash & ikon adaptif, mode uji (simulator) |

## Arsitektur

```text
┌──────────────────────────┐
│   Aplikasi Android       │
│   Flutter · APK          │
└───────┬─────────┬────────┘
        │         │  HTTPS + API key
 Wi-Fi lokal      │
 (tanpa internet) │
        ▼         ▼
┌──────────────┐ ┌──────────────────────┐
│   ESP32      │ │  Server Node.js      │
│ sensor+pompa │◄┤  REST · store · AI   │
└──────────────┘ └───────────┬──────────┘
                             │
                             ▼
              Firebase · ntfy · Telegram · Gemini
```

- **Lokal** — aplikasi dan alat berada di satu jaringan Wi-Fi; tidak butuh internet.
- **Cloud** — aplikasi dan alat sama-sama menghubungi server; bisa dari jaringan berbeda.
- **Otomatis** — aplikasi mencoba lokal dulu, lalu cloud bila alat tidak ditemukan.

Detail komponen, alur data, dan protokol perintah ada di [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) dan [docs/PROTOCOL.md](docs/PROTOCOL.md).

## Struktur repositori

```text
firmware/akar_siaga_esp32/   Sketch Arduino untuk ESP32 (versi 5.2)
firmware/tools/              Uji sintaks & logika firmware di komputer
app_src/                     Aplikasi Flutter (dasar, tanpa Firebase)
app_firebase/                Overlay Firebase (aktif bila secret tersedia)
server/                      Server Node.js tanpa dependensi: src/ + test/
scripts/                     Deploy panel, patch Android, branding
branding/                    Logo, ikon, splash, dan aset Play Store
docs/                        Arsitektur, protokol, pengembangan, troubleshooting
.github/workflows/           android.yml · firmware.yml + utilitas repo
```

## Mulai cepat

### Prasyarat

- **Firmware:** Arduino IDE / `arduino-cli` dengan core **ESP32** dan library *DHT sensor library* + *Adafruit Unified Sensor*.
- **Server:** Node.js **18+** (tanpa `npm install`, tanpa dependensi eksternal).
- **Aplikasi:** Flutter **stable** (Dart 3.3+) untuk build lokal, atau cukup GitHub Actions untuk menghasilkan APK.

### 1. Alat (ESP32)

Wiring mengikuti dua gambar rangkaian: **sensor/input** dan **daya/pompa**.

| Komponen | Pin |
|---|---|
| Sensor kelembapan tanah | `GPIO34` |
| Relay pompa | `GPIO26` |
| Float switch (tangki) | `GPIO27` |
| DHT11/DHT22 | `GPIO4` |
| Buzzer | `GPIO25` |
| Tombol | `GPIO13` |
| LED | `GPIO2` |

Buka `firmware/akar_siaga_esp32/akar_siaga_esp32.ino`, pilih board **ESP32 Dev Module**, lalu upload.

- Bip saat menyala: **1×** = mode Hotspot, **2×** = mode Router.
- Tahan tombol **> 3 detik** untuk berganti mode.
- DHT22 dipilih di aplikasi (**Setelan → Alarm & sensor**) lalu restart alat, atau ubah default `dhtType` di `loadCfg()`.

### 2. Server

Server berjalan di panel Pterodactyl (egg Node.js 18+, startup file `server.js`) atau VPS biasa. Konfigurasi lewat `server/config.json` (salin dari `server/config.example.json`) atau variabel environment:

| Kunci | Fungsi |
|---|---|
| `API_KEY` | **Wajib**, minimal 8 karakter, panjang dan acak |
| `PUBLIC_URL` | Alamat server dari luar (mis. `https://akar.domainmu.com`). Bila diisi, log menampilkan **kode sambung** yang mengisi aplikasi otomatis |
| `SIMULATOR` | `1` = aktifkan **mode uji** (alat virtual `AkarSiaga-DEMO`) |
| `SIM_SPEED` | Kecepatan tanah mengering di simulator (bawaan `6`) |
| `GEMINI_API_KEY` | Kunci Google AI Studio (mengaktifkan fitur AI) |
| `GEMINI_MODEL` | Nama model; bawaan `gemini-3.5-flash-lite` |
| `TZ_OFFSET_H` | Zona waktu ringkasan harian (bawaan `7` = WIB) |
| `AI_DAILY_LIMIT` | Batas pemakaian AI per alat per hari (bawaan `30`) |
| `TG_BOT_TOKEN` | Token bot Telegram (opsional) |
| `NTFY_SERVER` | Server ntfy (bawaan `https://ntfy.sh`) |
| `FIREBASE_SA_FILE` | Nama file service account Firebase (bawaan `firebase-service-account.json`) |

Jalankan:

```bash
cd server
node server.js
```

Kunci AI hanya ada di server, tidak pernah di aplikasi. `config.json`, `data.json`, dan service account **tidak** di-commit (lihat `.gitignore`) dan **tidak** ikut terunggah oleh skrip deploy. Log startup menunjukkan fitur mana yang aktif.

**HTTPS (Cloudflare Tunnel):** jalankan `cloudflared` di mesin yang bisa menjangkau `IP:PORT` server, lalu arahkan hostname ke `http://IP:PORT`. Alat memakai TLS tanpa verifikasi sertifikat — cukup untuk prototipe/lomba.

### 3. Aplikasi (APK)

Push ke repo → tab **Actions** → **Build APK** → unduh artifact `AkarSiaga-apk`.

Tanpa Firebase, build tetap berjalan normal (notifikasi lewat ntfy/Telegram dan notifikasi lokal). Untuk build lokal:

```bash
flutter create --platforms=android --org id.akarsiaga --project-name akar_siaga build_app
rm -rf build_app/lib build_app/test && cp -r app_src/. build_app/
python3 scripts/patch_android.py build_app
cd build_app && flutter pub get && flutter build apk --release
```

## Build otomatis

| Workflow | Pemicu | Hasil |
|---|---|---|
| [`android.yml`](.github/workflows/android.yml) | Perubahan `app_src/`, `app_firebase/`, `branding/`, `scripts/patch_android.py` | APK release sebagai artifact |
| [`firmware.yml`](.github/workflows/firmware.yml) | Perubahan `firmware/` (push/PR) | Uji logika + compile + `.bin` siap flash |

Deploy server dilakukan **manual** dari mesin lokal agar tidak ada perubahan otomatis ke panel:

```bash
PTERO_URL=panel.contoh.com \
PTERO_CLIENT_KEY=ptlc_... \
PTERO_SERVER_ID=uuid-server \
node scripts/deploy-panel.js
```

Skrip hanya mengunggah isi `server/` dan tidak pernah menimpa `data.json`, `config.json`, maupun
`firebase-service-account.json`. Simpan kunci sebagai environment variable — jangan di file repo,
chat, atau issue.

## Push Firebase (opsional)

1. Firebase Console → buat proyek → tambah aplikasi **Android** dengan package persis `id.akarsiaga.akar_siaga`.
2. Unduh `google-services.json` → simpan seluruh isinya di GitHub Secret **`GOOGLE_SERVICES_JSON`** → jalankan ulang build.
3. *Project settings → Service accounts → Generate new private key* → unggah file ke folder server di panel sebagai `firebase-service-account.json` (lewat File Manager; **jangan** lewat GitHub atau chat).
4. Aplikasi → **Setelan → Notifikasi push**: HP terdaftar otomatis, tekan **Kirim tes**.

## Setup pertama

1. **Server:** isi `API_KEY` dan `PUBLIC_URL`, lalu jalankan. Salin baris **Kode sambung** dari log server.
2. **Aplikasi:** buka aplikasi. Kode di clipboard terdeteksi otomatis (*"Pakai kode?"*), URL dan kunci terisi sendiri. Atau lewat **Setelan → Tempel kode sambung**.
3. **Pasang alat baru** (Beranda atau Setelan): nyalakan alat, sambungkan HP ke Wi-Fi `AkarSiaga-XXXX` (sandi bisa disalin dari layar), alat terdeteksi sendiri, isi **nama dan sandi Wi-Fi rumah**, lalu tekan **Hubungkan alat**. Aplikasi menunggu dan terhubung sendiri; ID alat terisi otomatis.

Berikutnya aplikasi langsung tersambung saat dibuka.

## Mode uji (alat belum jadi)

Set `SIMULATOR=1` di server. Alat virtual **AkarSiaga-DEMO** muncul dan dipilih otomatis bila belum ada alat asli. Simulator memakai jalur yang sama dengan alat asli (kejadian, push, riwayat, AI). Di **Setelan → Pengaturan lanjutan → Uji (simulator)** tersedia tombol pemicu: tanah kering, air habis, selang bocor, alat offline, dan lain-lain. Matikan lewat **Setelan** (*Pakai alat uji*) atau hapus `SIMULATOR` setelah alat asli siap.

## Asisten AI

**Beranda → Asisten AI** menyediakan tanya jawab (konteks otomatis: kelembapan, suhu, riwayat 24 jam, pengaturan), saran pengaturan dengan tombol **Terapkan**, ringkasan 24 jam, dan penjelasan peringatan (ketuk peringatan di Riwayat).

AI hanya **menyarankan**. Usulan dipangkas server ke rentang aman (batas siram ±15 poin; lama/jeda maks 2× dan min ½ nilai sekarang), dan pompa tetap dikendalikan aturan + pengaman di alat.

## Ikon, splash, dan branding

Sumber logo: `branding/akar_siaga_original.svg`. Jalankan:

```bash
python3 scripts/make_branding.py
```

Skrip memperbaiki artwork dan menghasilkan seluruh resource Android (ikon adaptive, ikon lama, ikon notifikasi, splash Android 12) ke `branding/android/res`, lalu `patch_android.py` memasangnya saat build.

> Catatan: path asli artwork memuat `M x y <titik implisit>` yang seharusnya relatif sehingga tergambar rusak; skrip memperbaikinya (terbukti 0 piksel berbeda).

## Pengujian

```bash
cd server && node test/smoke.js          # 82 uji: Firebase (JWT RSA), Gemini, kuota, simulator, diagnosa push, validasi
python3 scripts/test_patch_android.py    # patch Gradle Kotlin DSL & Groovy + branding
sh firmware/tools/check_firmware.sh      # sintaks firmware (header Arduino tiruan)
sh firmware/tools/run_logic_test.sh      # logika firmware di komputer (tunda, dosis, tangki, jam larangan)
```

Belum teruji di lingkungan pengembangan ini: kompilasi Dart/Flutter, firmware di ESP32, panel Pterodactyl, dan Firebase/Gemini sungguhan. Bila build pertama gagal, kirim log Actions-nya.

## Dokumentasi

| Dokumen | Isi |
|---|---|
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Komponen, alur data, mode koneksi, keamanan |
| [docs/PROTOCOL.md](docs/PROTOCOL.md) | Protokol perintah alat dan endpoint server |
| [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) | Setup pengembangan, build, dan alur rilis |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | Masalah umum: notifikasi, koneksi, build |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Cara berkontribusi dan standar commit |
| [SECURITY.md](SECURITY.md) | Melaporkan celah keamanan |
| [CHANGELOG.md](CHANGELOG.md) | Riwayat versi |

## Lisensi

Dirilis di bawah [MIT License](LICENSE) © 2026 Akar Siaga.
