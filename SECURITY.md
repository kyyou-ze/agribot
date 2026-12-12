# Kebijakan Keamanan

## Melaporkan celah keamanan

Jangan membuka **issue publik** untuk celah keamanan. Laporkan secara privat lewat
[GitHub Security Advisories](https://github.com/kyyou-ze/Akar-Siaga/security/advisories/new)
atau hubungi pemelihara repo. Sertakan:

- deskripsi masalah dan dampaknya,
- langkah reproduksi,
- versi/commit yang terdampak,
- saran perbaikan bila ada.

Kami akan menindaklanjuti secepatnya dan memberi kredit bila diinginkan.

## Rahasia yang tidak boleh di-commit

File berikut sudah diabaikan oleh `.gitignore` dan **tidak boleh** masuk repositori:

- `server/config.json` dan `server/data.json`
- `server/firebase-service-account.json`
- `google-services.json`
- `*.keystore`

Kunci lain (`API_KEY`, `GEMINI_API_KEY`, `TG_BOT_TOKEN`, `PTERO_CLIENT_KEY`,
`GOOGLE_SERVICES_JSON`) harus disimpan sebagai **GitHub Secrets** atau environment
server, bukan di source code.

> Jika sebuah token/kunci sempat terekspos (chat, issue, commit), anggap kunci itu
> sudah bocor. **Cabut dan buat ulang** kunci tersebut. Menghapus commit saja tidak
> cukup karena nilainya masih ada di riwayat Git.

## Model ancaman singkat

- Server mewajibkan header `x-api-key` untuk semua endpoint selain `/`.
- Kunci hanya dikirim lewat HTTPS; jangan memakai HTTP publik.
- Firmware memakai TLS tanpa verifikasi sertifikat (cukup untuk prototipe). Untuk
  produksi, pasang sertifikat yang valid dan aktifkan verifikasi.
- Asisten AI hanya menerima ringkasan data sensor, bukan kredensial Wi-Fi atau API key.
- Perintah dari aplikasi dibatasi panjang dan formatnya sebelum diteruskan ke alat.
