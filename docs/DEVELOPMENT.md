# Pengembangan

## Prasyarat

| Bagian | Kebutuhan |
|---|---|
| Firmware | Arduino IDE atau `arduino-cli`, core ESP32, library *DHT sensor library* + *Adafruit Unified Sensor* |
| Server | Node.js 18+ (tanpa `npm install`) |
| Aplikasi | Flutter stable (Dart 3.3+), JDK 17 untuk build Android |
| Skrip | Python 3 (untuk branding dan patch Android) |

## Server lokal

```bash
cd server
API_KEY=kunci-rahasia-panjang SIMULATOR=1 node server.js
```

Server berjalan di `http://localhost:3000`. Dengan `SIMULATOR=1`, alat virtual
`AkarSiaga-DEMO` langsung tersedia sehingga aplikasi bisa diuji tanpa hardware.

Konfigurasi juga bisa lewat `server/config.json`:

```bash
cp server/config.example.json server/config.json
```

File `config.json`, `data.json`, dan service account tidak di-commit.

## Pengujian

```bash
cd server && node test/smoke.js
python3 scripts/test_patch_android.py
sh firmware/tools/check_firmware.sh
sh firmware/tools/run_logic_test.sh
```

`smoke.js` menguji Firebase (JWT RSA), Gemini, kuota AI, simulator, diagnosa push, dan
validasi input tanpa memanggil layanan eksternal sungguhan.

## Build aplikasi

Cara cepat (sama seperti CI):

```bash
flutter create --platforms=android --org id.akarsiaga --project-name akar_siaga build_app
rm -rf build_app/lib build_app/test
cp -r app_src/. build_app/
python3 scripts/patch_android.py build_app
cd build_app
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter build apk --release
```

APK ada di `build_app/build/app/outputs/flutter-apk/app-release.apk`.

### Dengan Firebase

```bash
cp app_firebase/lib/push/push_service.dart build_app/lib/push/push_service.dart
# letakkan google-services.json di build_app/android/app/
python3 scripts/patch_android.py build_app --firebase
cd build_app && flutter pub add firebase_core firebase_messaging
```

## Build firmware

```bash
arduino-cli core install esp32:esp32
arduino-cli lib install "DHT sensor library" "Adafruit Unified Sensor"
arduino-cli compile \
  --fqbn esp32:esp32:esp32:PartitionScheme=huge_app \
  --output-dir build_fw \
  firmware/akar_siaga_esp32
```

CI juga menggabungkan hasil compile menjadi satu file `.merged.bin` yang bisa di-flash
ke alamat `0x0`, plus `FLASH_ALAMAT.txt` berisi alamat tiap file.

## Alur CI/CD

| Workflow | Tugas |
|---|---|
| `android.yml` | Build APK release, unggah artifact |
| `firmware.yml` | Uji sintaks & logika, compile, unggah `.bin` |

Workflow lain (`blank.yml`, `blnk.yml`, `bla.yml`) adalah utilitas repo yang dipertahankan.
`deploy-server.yml` sengaja dihapus agar perubahan di `server/` tidak ter-deploy otomatis.

### Deploy server manual

```bash
cd server && node test/smoke.js
cd ..
PTERO_URL=panel.contoh.com \
PTERO_CLIENT_KEY=ptlc_... \
PTERO_SERVER_ID=uuid-server \
node scripts/deploy-panel.js
```

Skrip tidak menimpa `data.json`, `config.json`, dan `firebase-service-account.json`.

## Menambah fitur

1. Mulai dari server (`server/src/`) bila menyangkut data atau aturan.
2. Perbarui protokol di [PROTOCOL.md](PROTOCOL.md) bila format perintah berubah.
3. Sesuaikan firmware (`handleCmd`, `statusLine`) dan aplikasi (`state.dart`) agar tetap sinkron.
4. Tambah kasus uji di `server/test/smoke.js` atau `firmware/tools/logic_test.cpp`.
5. Perbarui `CHANGELOG.md` dan dokumentasi yang relevan.

## Rilis

1. Perbarui versi di `app_src/pubspec.yaml`, `server/package.json`, dan `FW_VER` firmware.
2. Perbarui `CHANGELOG.md`.
3. Push ke `main`; artifact APK dan firmware dibuat otomatis.
4. Deploy server secara manual dengan skrip di atas setelah pengujian lolos.
