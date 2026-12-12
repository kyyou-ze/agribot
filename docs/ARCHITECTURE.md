# Arsitektur

Akar Siaga terdiri dari tiga bagian yang bisa berjalan sendiri-sendiri: alat (ESP32),
server (Node.js), dan aplikasi Android (Flutter). Tidak ada dependensi wajib di server,
sehingga satu proses Node.js sudah cukup untuk prototipe.

## Komponen

| Komponen | Lokasi | Tanggung jawab |
|---|---|---|
| Firmware | `firmware/akar_siaga_esp32/` | Membaca sensor, menjalankan aturan penyiraman, menyajikan HTTP lokal, sinkron ke cloud |
| Server | `server/` | Menyimpan status & riwayat, mendeteksi kejadian, meneruskan perintah, push, AI |
| Aplikasi | `app_src/` (+ `app_firebase/`) | UI, pemasangan alat, koneksi lokal/cloud, notifikasi, asisten AI |
| Simulator | `server/src/simulator.js` | Alat virtual `AkarSiaga-DEMO` yang memakai jalur data yang sama |

## Mode koneksi

```text
Mode Otomatis (bawaan)
        │
        ├─► coba Wi-Fi lokal  ── alat ditemukan? ──► pakai lokal (tanpa internet)
        │
        └─► jika tidak        ──► pakai cloud (server + API key)
```

- **Lokal** — aplikasi mengirim perintah ke IP alat di port `80` (`/api/all`, `/api/cmd`).
  Alat juga mengirim beacon UDP `AKARSIAGA,<ip>` ke port `4210` agar bisa ditemukan.
- **Cloud** — alat meng-`POST` seluruh status ke `/api/device/sync` setiap ±2 detik.
  Server menyimpan status, mendeteksi kejadian, dan mengembalikan perintah yang menunggu.
  Aplikasi membaca status lewat `/api/app/state` dan mengirim perintah lewat `/api/app/cmd`.
- **Hotspot** — `AkarSiaga-XXXX` (sandi `akarsiaga123`) hanya dipakai saat pemasangan alat
  baru. Setelah SSID/password rumah dikirim (`W:`), alat restart ke mode router.

## Alur data

```text
Sensor ──► firmware ──► status line ──► server /api/device/sync
                                             │
                                             ├─► simpan status + sampel (±30 dtk)
                                             ├─► deteksi kejadian (tanki, sensor, pompa, offline)
                                             ├─► push (Firebase / ntfy / Telegram)
                                             └─► kembalikan antrean perintah ke alat

Aplikasi ──► /api/app/state ──► render UI
         └─► /api/app/cmd   ──► antrean perintah ──► alat
```

Server menyimpan data di `server/data.json` (di-`save` tiap 30 detik dan saat shutdown).
Sampel riwayat disimpan maksimal ±3 hari, kejadian maksimal 200 per alat, dan antrean
perintah maksimal 30 item agar memori tetap terkendali.

## Kejadian yang dideteksi server

| Kejadian | Sumber |
|---|---|
| Alat offline | Tidak ada data > `OFFLINE_AFTER_S` (bawaan 90 detik) |
| Alat online kembali | Data pertama setelah offline |
| Tangki habis / hampir habis | Float switch dan persentase tangki |
| Sensor tanah / DHT bermasalah | Flag error pada status line |
| Penyiraman selesai | Perubahan status pompa |
| Penyiraman kurang efektif | Kelembapan tidak naik setelah `INEFFECTIVE_CHECK_S` |
| Tanah kering saat mode manual | Kelembapan di bawah ambang |

Setiap kejadian bisa memicu push sesuai preferensi di aplikasi (`w`, `p`, `d`, `o`).

## Keamanan

- Semua endpoint server (kecuali `/`) membutuhkan header `x-api-key`.
- ID alat divalidasi dengan `^[\w-]{3,40}$`; perintah dibatasi format dan panjangnya.
- Kunci Gemini hanya ada di server. Aplikasi tidak pernah menerima kunci AI.
- Saran AI dibatasi server ke rentang aman sebelum diterapkan ke pengaturan.
- Firmware memakai `setInsecure()` untuk HTTPS agar mudah dipakai di prototipe.
  Untuk produksi, gunakan sertifikat valid dan verifikasi penuh.

## Batasan yang diketahui

- Satu server melayani banyak alat, tetapi belum ada autentikasi per pengguna.
- Riwayat disimpan di file JSON, bukan basis data; cukup untuk puluhan alat.
- Firmware belum mendukung OTA update.
