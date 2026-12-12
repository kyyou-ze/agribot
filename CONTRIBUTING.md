# Berkontribusi

Terima kasih sudah ingin membantu Akar Siaga. Panduan ini menjaga perubahan tetap
konsisten dan mudah ditinjau.

## Alur kerja

1. Fork repositori dan buat branch dari `main`:
   ```bash
   git checkout -b feat/nama-fitur
   ```
2. Buat perubahan sekecil dan sefokus mungkin.
3. Jalankan pengujian yang relevan (lihat di bawah).
4. Commit dengan pesan yang jelas, lalu buka Pull Request ke `main`.

## Konvensi commit

Gunakan awalan berikut:

| Awalan | Contoh |
|---|---|
| `feat:` | `feat: tambah jadwal siram kelima` |
| `fix:` | `fix: perbaiki fallback cloud saat Wi-Fi putus` |
| `docs:` | `docs: perjelas cara pasang alat` |
| `refactor:` | `refactor: pisahkan helper validasi status` |
| `test:` | `test: tambah kasus tangki kosong` |
| `chore:` | `chore: perbarui workflow Actions` |

## Pengujian sebelum PR

```bash
cd server && node test/smoke.js
python3 scripts/test_patch_android.py
sh firmware/tools/check_firmware.sh
sh firmware/tools/run_logic_test.sh
```

Bila mengubah UI Flutter, lampirkan screenshot sebelum/sesudah di PR.

## Standar kode

- **Firmware:** ikuti gaya sketch yang ada; hindari alokasi dinamis di loop.
- **Server:** Node.js 18+, tanpa dependensi baru bila memungkinkan; validasi input.
- **Aplikasi:** jangan menaruh kunci API/AI di aplikasi; semua lewat server.
- **Dokumentasi:** bahasa Indonesia, kalimat singkat, contoh perintah yang bisa disalin.

## Keamanan

Jangan pernah menempel token, kunci API, service account, atau data pribadi di issue,
PR, maupun commit. Baca [SECURITY.md](SECURITY.md) untuk pelaporan celah keamanan.
