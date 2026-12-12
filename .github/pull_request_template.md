## Ringkasan

Jelaskan perubahan ini secara singkat.

## Jenis perubahan

- [ ] Perbaikan bug
- [ ] Fitur baru
- [ ] Dokumentasi
- [ ] Refactor / pengujian
- [ ] Perubahan workflow / CI

## Bagian yang terdampak

- [ ] Firmware (`firmware/`)
- [ ] Server (`server/`)
- [ ] Aplikasi (`app_src/`, `app_firebase/`)
- [ ] Dokumentasi (`README.md`, `docs/`)
- [ ] Workflow (`.github/workflows/`)

## Cara menguji

Jelaskan langkah pengujian dan hasilnya.

```bash
cd server && node test/smoke.js
python3 scripts/test_patch_android.py
sh firmware/tools/check_firmware.sh
sh firmware/tools/run_logic_test.sh
```

## Checklist

- [ ] Sudah menjalankan pengujian yang relevan.
- [ ] Sudah memperbarui dokumentasi / `CHANGELOG.md` bila perlu.
- [ ] Tidak ada token, kunci API, service account, atau data pribadi di perubahan ini.
- [ ] Perubahan konsisten dengan gaya kode di sekitarnya.
