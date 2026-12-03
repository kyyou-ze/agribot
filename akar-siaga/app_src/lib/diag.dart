import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'link.dart';
import 'push/push_service.dart';
import 'state.dart';

/// Satu langkah pemeriksaan: lolos atau tidak, plus penjelasan yang bisa ditindaklanjuti.
class Check {
  final bool ok;
  final String title, detail;
  const Check(this.ok, this.title, [this.detail = '']);
}

/// Terjemahkan error jaringan menjadi petunjuk yang bisa dilakukan pengguna.
String explainError(Object e) {
  if (e is ApiError) {
    switch (e.code) {
      case 401:
        return 'Kunci API salah (HTTP 401). Samakan dengan API_KEY di server.';
      case 403:
        return 'Diblokir (HTTP 403). Biasanya Cloudflare: matikan Bot Fight Mode / Access untuk alamat ini.';
      case 404:
        return 'Tidak ditemukan (HTTP 404). Alat/ID itu belum pernah mengirim data ke server.';
      case 502:
      case 503:
      case 530:
        return 'Server tidak aktif di balik tunnel (HTTP ${e.code}). Cek server dan cloudflared.';
      default:
        return 'Server menjawab HTTP ${e.code}.';
    }
  }
  if (e is TimeoutException) return 'Waktu habis: server lambat, diblokir, atau port tertutup.';
  if (e is SocketException) return 'Tidak bisa menjangkau alamat itu (DNS/koneksi/port). Periksa URL dan internet HP.';
  if (e is TlsException) return 'Gagal HTTPS (sertifikat/TLS). Pakai http:// bila server tidak punya HTTPS.';
  if (e is FormatException) return 'Alamat tidak valid.';
  return '${e.runtimeType}: $e';
}

/// Periksa koneksi ke server langkah demi langkah (alamat -> terjangkau -> kunci -> alat -> AI).
Future<List<Check>> diagnoseServer(AppState s) async {
  final out = <Check>[];
  final base = normUrl(s.serverUrl);
  if (base.isEmpty || s.apiKey.isEmpty) return [const Check(false, 'Alamat & kunci', 'Isi URL server dan kunci API dulu.')];
  final uri = Uri.tryParse(base);
  if (uri == null || uri.host.isEmpty) return [Check(false, 'Alamat server', 'Alamat tidak valid: ${s.serverUrl}')];
  out.add(Check(true, 'Alamat server', base));

  try {
    final r = await http.get(Uri.parse('$base/')).timeout(const Duration(seconds: 8));
    if (r.statusCode == 200 && r.body.contains('server OK')) {
      out.add(const Check(true, 'Server terjangkau', 'Server Akar Siaga menjawab.'));
    } else {
      out.add(Check(false, 'Server menjawab, tetapi bukan server Akar Siaga', explainError(ApiError(r.statusCode, ''))));
      return out;
    }
  } catch (e) {
    out.add(Check(false, 'Server tidak terjangkau', explainError(e)));
    return out;
  }

  final api = s.serverApi()!;
  try {
    await api.getText('/api/ai/status', {});
    out.add(const Check(true, 'Kunci API benar'));
  } catch (e) {
    out.add(Check(false, 'Kunci API', explainError(e)));
    return out;
  }

  try {
    final list = await s.fetchDevices();
    s.knownDevices = list;
    if (list.isEmpty) {
      out.add(const Check(false, 'Alat', 'Belum ada alat yang tersambung ke server. Pasang alat, atau aktifkan SIMULATOR=1 di server untuk mode uji.'));
    } else {
      final mine = list.where((d) => d.id == s.devId).toList();
      if (s.devId.isNotEmpty && mine.isNotEmpty) {
        out.add(Check(mine.first.online, 'Alat ${s.devId}', mine.first.online ? 'Online.' : 'Dikenal server, tetapi sedang offline.'));
      } else {
        final pick = await s.autoSelectDevice();
        out.add(Check(pick == null, 'Alat', pick ?? 'Dipilih otomatis: ${s.devId}'));
      }
    }
  } catch (e) {
    out.add(Check(false, 'Daftar alat', explainError(e)));
  }

  try {
    final j = await api.getJson('/api/ai/status', {});
    final on = j['enabled'] == true;
    out.add(Check(on, 'Asisten AI', on ? 'Aktif (model ${j['model']}).' : 'Belum aktif: isi GEMINI_API_KEY di server.'));
  } catch (_) {}
  return out;
}

/// Periksa semua mata rantai notifikasi push: APK -> izin -> token -> server -> pendaftaran -> hasil kirim terakhir.
Future<List<Check>> diagnosePush(AppState s) async {
  final out = <Check>[];
  out.add(pushAvailable
      ? const Check(true, 'APK memakai Firebase')
      : const Check(false, 'APK tanpa Firebase', 'Isi secret GOOGLE_SERVICES_JSON di GitHub lalu build ulang APK. Tanpa itu push saat aplikasi ditutup tidak mungkin.'));
  final perm = await Permission.notification.status;
  out.add(Check(perm.isGranted, 'Izin notifikasi', perm.isGranted ? 'Diizinkan.' : 'Ditolak. Buka pengaturan aplikasi dan izinkan notifikasi.'));
  if (pushAvailable) {
    final t = s.fcmToken;
    out.add(t != null
        ? Check(true, 'Token Firebase', '...${t.substring(t.length - 8)}')
        : const Check(false, 'Token Firebase belum didapat', 'Pastikan google-services.json untuk package id.akarsiaga.akar_siaga, dan HP punya Google Play Services serta internet.'));
  }
  final api = s.deviceApi();
  if (api == null) {
    out.add(const Check(false, 'Server & alat', 'Atur server dan pilih alat dulu (Setelan > Server).'));
    return out;
  }
  try {
    final j = await api.getJson('/api/app/push/status', {'id': s.devId});
    final fcm = j['fcm'] == true;
    final tokens = (j['tokens'] as num?)?.toInt() ?? 0, mismatch = (j['mismatch'] as num?)?.toInt() ?? 0;
    out.add(Check(fcm, 'Server siap mengirim lewat Firebase',
        fcm ? 'Proyek Firebase di server: ${j['pid']}' : 'Server belum punya firebase-service-account.json. Unggah lewat File Manager panel, lalu restart server.'));
    final appPid = pushProjectId();
    if (fcm && appPid != null && appPid.isNotEmpty && j['pid'] != appPid) {
      out.add(Check(false, 'Proyek Firebase tidak cocok', 'Aplikasi memakai "$appPid", server memakai "${j['pid']}". Pakai service account dari proyek yang sama dengan google-services.json.'));
    }
    out.add(Check(tokens > 0 && mismatch == 0, 'HP terdaftar di server',
        tokens == 0 ? 'Belum terdaftar. Tekan "Daftarkan HP ini".' : (mismatch > 0 ? '$mismatch token berasal dari proyek Firebase lain.' : '$tokens HP terdaftar.')));
    final last = j['last'];
    if (last is Map) {
      final res = (last['results'] as List?) ?? [];
      final bad = res.where((r) => r['ok'] != true).toList();
      out.add(Check(bad.isEmpty && res.isNotEmpty, 'Pengiriman terakhir ("${last['title']}")',
          res.isEmpty ? 'Tidak ada tujuan aktif saat itu.' : (bad.isEmpty ? '${res.length} terkirim.' : bad.map((r) => '${r['ch']}: ${r['detail']}').join('\n'))));
    } else {
      out.add(const Check(true, 'Pengiriman terakhir', 'Belum ada. Coba "Tes saat aplikasi ditutup".'));
    }
  } catch (e) {
    out.add(Check(false, 'Status push di server', explainError(e)));
  }
  return out;
}
