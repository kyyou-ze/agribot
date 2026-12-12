# Protokol

Dokumen ini merangkum format data antara alat, server, dan aplikasi. Semua teks
menggunakan UTF-8 dan dipisahkan baris baru (`\n`).

## Status line (alat → server)

Baris pertama `POST /api/device/sync` adalah status utama:

```text
soil,raw,temp,hum,water,pump,auto,min,run,wait,net,timeOk,rem,effMin,cloud,err,rssi,pz,tp
```

| # | Field | Arti |
|---|---|---|
| 0 | `soil` | Kelembapan tanah (%) |
| 1 | `raw` | Nilai ADC mentah sensor tanah |
| 2 | `temp` | Suhu udara (°C) |
| 3 | `hum` | Kelembapan udara (%) |
| 4 | `water` | `1` = tangki berisi, `0` = habis |
| 5 | `pump` | `1` = pompa menyala |
| 6 | `auto` | `A` = otomatis, `M` = manual |
| 7 | `min` | Ambang kelembapan minimum (%) |
| 8 | `run` | Lama siram (detik) |
| 9 | `wait` | Jeda antar siram (detik) |
| 10 | `net` | `?` = belum tersambung, `A` = hotspot, `S` = router |
| 11 | `timeOk` | `1` = jam alat sudah sinkron |
| 12 | `rem` | Sisa waktu pompa (detik) |
| 13 | `effMin` | Ambang efektif (sudah memperhitungkan smart panas) |
| 14 | `cloud` | `0` = mati, `1` = tersambung, `2` = gagal |
| 15 | `err` | Bitmask error: bit 0 sensor tanah, bit 1 DHT |
| 16 | `rssi` | Kekuatan sinyal Wi-Fi (dBm) |
| 17 | `pz` | Sisa jeda pompa (menit) |
| 18 | `tp` | Persentase tangki (%) |

Baris berikutnya adalah 4 baris jadwal dan satu baris konfigurasi:

```text
S:i,en,h,m,dur,days
C:id=...;name=...;ver=...;manrun=...;maxday=...;skip=...;flow=...;buzz=...;qs=...;qe=...;fpol=...;hT=...;hB=...;dht=...;cloud=...;tot=...;dc=...;tankcap=...;tankml=...;nw1=...;nw2=...
```

`days` adalah bitmask: bit 0 = Minggu, bit 6 = Sabtu (127 = setiap hari).

## Perintah (aplikasi/server → alat)

| Perintah | Efek |
|---|---|
| `M:A` / `M:M` | Mode otomatis / manual |
| `P:1` / `P:0` | Nyalakan (maks `manrun`) / matikan pompa |
| `D:<ml>` | Siram sejumlah mililiter (dibatasi `manrun`) |
| `PZ:<menit>` | Jeda pompa; `0` membatalkan jeda |
| `T:<min>,<siram>,<jeda>` | Ubah ambang dan durasi penyiraman |
| `S:<i>,<en>,<h>,<m>,<dur>,<hari>` | Ubah jadwal ke-`i` (0–3) |
| `C:<kunci>=<nilai>` | Ubah pengaturan, mis. `C:manrun=30` |
| `K:D` / `K:W` | Kalibrasi tanah kering / basah |
| `K:R` | Reset basis tangki |
| `Z:<epoch>,<offset_detik>` | Set jam alat |
| `W:<ssid>\t<sandi>` | Simpan Wi-Fi rumah |
| `V:<url>\t<kunci>` | Simpan URL & kunci server cloud |
| `N:A` / `N:S` | Pindah mode hotspot / router |
| `R:1` / `R:F` | Restart / reset pabrik |

Kunci `C:` yang dikenal: `name`, `apw`, `manrun`, `maxday`, `skip`, `flow`, `buzz`,
`qs`, `qe`, `fpol`, `hT`, `hB`, `dht`, `cloud`, `tankcap`, `nw1`, `nw2`.

## Endpoint server

Semua endpoint wajib header `x-api-key`, kecuali `GET /`.

### Dari alat

| Metode | Path | Header tambahan | Fungsi |
|---|---|---|---|
| `POST` | `/api/device/sync` | `x-device-id` | Kirim status, terima perintah |

### Dari aplikasi

| Metode | Path | Fungsi |
|---|---|---|
| `GET` | `/api/app/devices` | Daftar alat (id, nama, online, simulator) |
| `GET` | `/api/app/state?id=` | Status terbaru + konfigurasi |
| `POST` | `/api/app/cmd?id=` | Kirim satu perintah |
| `GET` | `/api/app/history?id=&hours=` | Sampel dan kejadian (maks 72 jam) |
| `GET/POST` | `/api/app/notify?id=` | Baca/ubah preferensi notifikasi |
| `POST` | `/api/app/push?id=` | Daftarkan/cabut token Firebase |
| `GET` | `/api/app/push/status?id=` | Diagnosa push |
| `POST` | `/api/app/test?id=&delay=` | Kirim notifikasi tes |

### Simulator dan AI

| Metode | Path | Fungsi |
|---|---|---|
| `GET` | `/api/sim/status` | Status mode uji |
| `POST` | `/api/sim/scenario?name=&secs=` | Picu skenario simulator |
| `GET` | `/api/ai/status` | Status AI dan sisa kuota |
| `POST` | `/api/app/ai/chat?id=` | Tanya jawab asisten |
| `POST` | `/api/app/ai/advice?id=` | Saran pengaturan |

Contoh:

```bash
curl -H "x-api-key: $API_KEY" https://akar.domainmu.com/api/app/state?id=AkarSiaga-DEMO
curl -X POST -H "x-api-key: $API_KEY" \
  --data 'P:1' 'https://akar.domainmu.com/api/app/cmd?id=AkarSiaga-DEMO'
```
