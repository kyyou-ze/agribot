# Changelog

Semua perubahan penting pada proyek ini dicatat di sini.
Format mengikuti [Keep a Changelog](https://keepachangelog.com/id/1.1.0/) dan
[Semantic Versioning](https://semver.org/lang/id/).

## [Unreleased]

### Ditambahkan
- Dokumentasi arsitektur, protokol, pengembangan, dan troubleshooting di `docs/`.
- `LICENSE` (MIT), `SECURITY.md`, `CONTRIBUTING.md`, template issue/PR, dan Dependabot.
- Badge status CI dan logo pada README.

### Diubah
- Workflow Android dan firmware diganti nama menjadi `android.yml` dan `firmware.yml`.
- README disusun ulang: fitur, arsitektur, mulai cepat, dan tautan dokumentasi.

### Dihapus
- Folder `akar-siaga/` yang hanya berisi duplikat workflow.
- Workflow `deploy-server.yml` agar perubahan di `server/` tidak ter-deploy otomatis; deploy kini manual lewat `scripts/deploy-panel.js`.

## [6.0.0] - 2026-12-08

### Ditambahkan
- Diagnosa push bertahap dan tombol tes notifikasi saat aplikasi ditutup.
- Mode uji (simulator) dengan skenario tanah kering, air habis, selang bocor, dan offline.
- Asisten AI Gemini dengan pembatasan saran ke rentang aman.
- Dukungan notifikasi Firebase, ntfy, dan Telegram.

## [5.2.0] - 2026-12-01

### Diubah
- Penyempurnaan logika penyiraman: batas harian, jam larangan, dan deteksi penyiraman tidak efektif.
- Kalibrasi tanah kering/basah dari aplikasi (`K:D` / `K:W`).

## [5.0.0] - 2026-11-20

### Ditambahkan
- Mode koneksi Otomatis (Wi-Fi lokal dengan fallback ke cloud).
- Pemasangan alat terpandu lewat hotspot `AkarSiaga-XXXX` dan kode sambung.
