import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'diag.dart';
import 'setting_widgets.dart';
import 'state.dart';
import 'widgets.dart';

String _hh(int v) => '${two(v)}:00';
String _uptime(int m) => m >= 1440 ? '${m ~/ 1440} hari ${(m % 1440) ~/ 60} jam' : (m >= 60 ? '${m ~/ 60} jam ${m % 60} mnt' : '$m mnt');
String _signal(int r) => r == 0 ? 'tidak diketahui' : (r > -60 ? 'sangat baik' : (r > -70 ? 'baik' : (r > -80 ? 'cukup' : 'lemah - dekatkan alat ke router')));

Future<bool> _ask(BuildContext c, String title, String msg) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Lanjut')),
        ],
      ),
    ) ??
    false;

Widget _note(BuildContext c, String t) => Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 10), child: Text(t, style: Theme.of(c).textTheme.bodySmall));

// ======================= Penyiraman pintar =======================
class SprinklerPage extends StatelessWidget {
  final AppState s;
  const SprinklerPage(this.s, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (c, _) {
          final en = s.connected;
          return subPage(c, 'Penyiraman pintar', [
            if (!en) _note(c, 'Hubungkan ke alat untuk mengubah pengaturan ini.'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SliderSet(title: 'Maks. siram per hari', value: s.cfgInt('maxday', 0), min: 0, max: 30, enabled: en, fmt: (v) => v == 0 ? 'Tanpa batas' : '$v kali', help: 'Pengaman bila sensor error.', onSave: (v) => s.setCfg('maxday', '$v')),
                SliderSet(title: 'Lama siram manual maks.', unit: ' dtk', value: s.cfgInt('manrun', 30), min: 5, max: 60, enabled: en, help: 'Pompa mati sendiri setelah waktu ini.', onSave: (v) => s.setCfg('manrun', '$v')),
                SliderSet(title: 'Lewati jadwal jika tanah sudah ≥', unit: '%', value: s.cfgInt('skip', 85), min: 40, max: 100, enabled: en, onSave: (v) => s.setCfg('skip', '$v')),
                SliderSet(title: 'Debit pompa', unit: ' ml/dtk', value: s.cfgInt('flow', 30), min: 1, max: 100, enabled: en, help: 'Ukur: pompa 10 detik ke gelas ukur, bagi 10. Dipakai untuk "siram sejumlah ml".', onSave: (v) => s.setCfg('flow', '$v')),
              ]),
            ),
            heading(c, 'Jam larangan siram'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SliderSet(title: 'Jangan siram otomatis mulai', value: s.cfgInt('nw1', 0), min: 0, max: 23, enabled: en, fmt: _hh, onSave: (v) => s.setCfg('nw1', '$v')),
                SliderSet(title: 'Sampai', value: s.cfgInt('nw2', 0), min: 0, max: 23, enabled: en, fmt: _hh, help: 'Jam mulai sama dengan jam sampai = fitur mati. Siram manual tetap boleh. Contoh: 11-15 menghindari siram di siang terik.', onSave: (v) => s.setCfg('nw2', '$v')),
              ]),
            ),
            heading(c, 'Cuaca panas'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SliderSet(title: 'Siram lebih sering jika suhu ≥', value: s.cfgInt('hT', 0), min: 0, max: 45, enabled: en, fmt: (v) => v == 0 ? 'Mati' : '$v°C', onSave: (v) => s.setCfg('hT', '$v')),
                SliderSet(title: 'Naikkan batas siram sebesar', unit: '%', value: s.cfgInt('hB', 10), min: 0, max: 30, enabled: en, help: 'Saat panas tanah cepat kering.', onSave: (v) => s.setCfg('hB', '$v')),
              ]),
            ),
            heading(c, 'Tangki air'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SliderSet(title: 'Kapasitas tangki', value: (s.cfgInt('tankcap', 0) / 1000).round(), min: 0, max: 20, enabled: en, fmt: (v) => v == 0 ? 'Tidak dipakai' : '$v L', help: 'Dengan kapasitas, alat memperkirakan sisa air dan memberi peringatan sebelum habis.', onSave: (v) => s.setCfg('tankcap', '${v * 1000}')),
                if (s.tankPct >= 0) Text('Perkiraan sisa: ${s.tankPct}%'),
                const SizedBox(height: 8),
                FilledButton.tonal(onPressed: en ? s.refillTank : null, child: const Text('Tangki baru diisi penuh')),
              ]),
            ),
          ]);
        },
      );
}

// ======================= Sensor & alarm =======================
class SensorPage extends StatelessWidget {
  final AppState s;
  const SensorPage(this.s, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (c, _) {
          final en = s.connected;
          return subPage(c, 'Sensor & alarm', [
            if (!en) _note(c, 'Hubungkan ke alat untuk mengubah pengaturan ini.'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                swTile('Buzzer alat', s.cfgInt('buzz', 1) == 1, en ? (v) => s.setCfg('buzz', v ? '1' : '0') : null),
                SliderSet(title: 'Buzzer diam mulai jam', value: s.cfgInt('qs', 22), min: 0, max: 23, enabled: en, fmt: _hh, onSave: (v) => s.setCfg('qs', '$v')),
                SliderSet(title: 'Buzzer aktif lagi jam', value: s.cfgInt('qe', 6), min: 0, max: 23, enabled: en, fmt: _hh, help: 'Jam mulai = jam aktif lagi berarti jam tenang mati.', onSave: (v) => s.setCfg('qe', '$v')),
              ]),
            ),
            heading(c, 'Float switch (sensor tangki)'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [ButtonSegment(value: 0, label: Text('Normal')), ButtonSegment(value: 1, label: Text('Terbalik'))],
                  selected: {s.cfgInt('fpol', 0)},
                  onSelectionChanged: en ? (v) => s.setCfg('fpol', '${v.first}') : null,
                ),
                const SizedBox(height: 6),
                Text('Pilih "Terbalik" bila air ada tapi terbaca habis.', style: Theme.of(c).textTheme.bodySmall),
              ]),
            ),
            heading(c, 'Sensor suhu'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [ButtonSegment(value: 11, label: Text('DHT11')), ButtonSegment(value: 22, label: Text('DHT22'))],
                  selected: {s.cfgInt('dht', 11)},
                  onSelectionChanged: en ? (v) => s.setCfg('dht', '${v.first}') : null,
                ),
                const SizedBox(height: 6),
                Text('Berlaku setelah alat di-restart.', style: Theme.of(c).textTheme.bodySmall),
              ]),
            ),
            heading(c, 'Kalibrasi sensor tanah'),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Nilai mentah sekarang: ${s.raw}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Angkat sensor ke udara lalu tekan KERING. Celup ke air sampai garis batas lalu tekan BASAH.', style: Theme.of(c).textTheme.bodySmall),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OutlinedButton(onPressed: en ? () => s.calibrate(true) : null, child: const Text('Set KERING'))),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton(onPressed: en ? () => s.calibrate(false) : null, child: const Text('Set BASAH'))),
                ]),
              ]),
            ),
          ]);
        },
      );
}

// ======================= Alat & perawatan =======================
class DevicePage extends StatefulWidget {
  final AppState s;
  const DevicePage(this.s, {super.key});
  @override
  State<DevicePage> createState() => _DevicePageState();
}

class _DevicePageState extends State<DevicePage> {
  late final TextEditingController _name = TextEditingController(text: widget.s.cfgStr('name', 'Akar Siaga'));
  final _apw = TextEditingController();
  AppState get s => widget.s;

  @override
  void dispose() {
    _name.dispose();
    _apw.dispose();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (c, _) {
          final en = s.connected, cs = Theme.of(c).colorScheme;
          final problems = <String>[
            if ((s.flags & 1) != 0) 'Sensor tanah tidak terbaca (cek kabel)',
            if ((s.flags & 2) != 0) 'Sensor suhu/udara (DHT) tidak terbaca',
            if ((s.flags & 4) != 0) 'Tangki air habis',
            if ((s.flags & 8) != 0) 'Alat gagal mengirim ke server (Cloud)',
          ];
          return subPage(c, 'Alat & perawatan', [
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Kesehatan alat', style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (!en) const Text('Hubungkan ke alat untuk melihat kondisinya.') else ...[
                  Text('Versi firmware: ${s.cfgStr('ver', '-')}'),
                  Text('Menyala sejak: ${_uptime(s.cfgInt('up', 0))}'),
                  Text('Sinyal WiFi: ${_signal(s.rssi)}${s.rssi != 0 ? ' (${s.rssi} dBm)' : ''}'),
                  Text('ID alat: ${s.cfgStr('id', '-')}'),
                  const SizedBox(height: 8),
                  if (problems.isEmpty)
                    Row(children: [Icon(Icons.check_circle, color: cs.primary, size: 18), const SizedBox(width: 8), const Text('Tidak ada masalah terdeteksi')])
                  else
                    for (final p in problems) Row(children: [Icon(Icons.error, color: cs.error, size: 18), const SizedBox(width: 8), Expanded(child: Text(p))]),
                ],
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: TextField(controller: _name, decoration: dec(c, label: 'Nama alat'))),
                  const SizedBox(width: 8),
                  FilledButton.tonal(onPressed: en ? () { s.setCfg('name', _name.text.trim()); _snack('Nama disimpan'); } : null, child: const Text('Simpan')),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: TextField(controller: _apw, obscureText: true, decoration: dec(c, label: 'Sandi WiFi pemasangan baru (min. 8)'))),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: en
                        ? () {
                            if (_apw.text.length < 8) {
                              _snack('Sandi minimal 8 karakter');
                              return;
                            }
                            s.setCfg('apw', _apw.text);
                            _apw.clear();
                            _snack('Berlaku setelah alat restart. Catat sandi barunya!');
                          }
                        : null,
                    child: const Text('Simpan'),
                  ),
                ]),
              ]),
            ),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Restart alat'),
                  onPressed: en ? () async { if (await _ask(c, 'Restart alat?', 'Koneksi terputus sebentar.')) await s.restartDevice(); } : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: cs.error),
                  icon: const Icon(Icons.delete_forever),
                  label: const Text('Reset alat'),
                  onPressed: en ? () async { if (await _ask(c, 'Reset alat?', 'Semua pengaturan, jadwal, WiFi, dan server di alat dihapus. Alat kembali ke mode pemasangan.')) await s.resetDevice(); } : null,
                ),
              ),
            ]),
          ]);
        },
      );
}

// ======================= Uji (simulator) =======================
class SimPage extends StatelessWidget {
  final AppState s;
  const SimPage(this.s, {super.key});
  @override
  Widget build(BuildContext c) => subPage(c, 'Uji (simulator)', [
        _note(c, 'Picu kejadian pada alat virtual untuk mencoba notifikasi, riwayat, dan AI.'),
        Panel(
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final e in const {
              'Tanah kering': 'dry',
              'Tanah basah': 'wet',
              'Air habis': 'tank_empty',
              'Isi tangki': 'refill',
              'Selang bocor': 'ineffective',
              'Sensor rusak': 'sensor_error',
              'Sensor normal': 'sensor_ok',
              'Alat offline': 'offline',
              'Reset': 'reset',
            }.entries)
              ActionChip(
                label: Text(e.key),
                onPressed: () async {
                  final m = await s.simScenario(e.value);
                  if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
                },
              ),
          ]),
        ),
      ]);
}

// ======================= Cek notifikasi =======================
class PushDiagPage extends StatefulWidget {
  final AppState s;
  const PushDiagPage(this.s, {super.key});
  @override
  State<PushDiagPage> createState() => _PushDiagPageState();
}

class _PushDiagPageState extends State<PushDiagPage> {
  List<Check>? _res;
  String? _msg;
  late final TextEditingController _ntfy = TextEditingController(text: widget.s.ntfy), _tg = TextEditingController(text: widget.s.tg);
  AppState get s => widget.s;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _ntfy.dispose();
    _tg.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() => _res = null);
    final r = await diagnosePush(s);
    if (mounted) setState(() => _res = r);
  }

  Future<void> _do(Future<String> f, {bool rerun = true}) async {
    final m = await f;
    if (!mounted) return;
    setState(() => _msg = m);
    if (rerun) _run();
  }

  @override
  Widget build(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    return subPage(c, 'Cek notifikasi', [
      Panel(child: _res == null ? const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())) : CheckList(_res!)),
      if (_msg != null) Panel(color: cs.primaryContainer, child: Text(_msg!, style: TextStyle(color: cs.onPrimaryContainer))),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton.tonal(onPressed: () => _do(s.registerPush(enable: true)), child: const Text('Daftarkan HP ini')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => _do(s.testServerNotify()), child: const Text('Tes sekarang')),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => _do(s.testServerNotify(delay: 10), rerun: false), child: const Text('Tes saat aplikasi ditutup (10 detik)')),
          TextButton(onPressed: _run, child: const Text('Periksa ulang')),
        ]),
      ),
      Panel(
        color: cs.tertiaryContainer.withValues(alpha: .5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Semua centang hijau tapi tetap tidak masuk saat aplikasi ditutup?', style: Theme.of(c).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('HP Xiaomi/Redmi/POCO, Oppo, Vivo, dan sebagian Samsung menghentikan aplikasi di latar belakang. Atur:\n'
              '1. Izin "Mulai otomatis / Autostart" untuk Akar Siaga.\n'
              '2. Baterai: "Tanpa batasan" untuk Akar Siaga.\n'
              '3. Kunci aplikasi di daftar aplikasi terbaru (ikon gembok).\n'
              '4. Notifikasi: izinkan semua.'),
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: openAppSettings, child: const Text('Buka pengaturan aplikasi'))),
        ]),
      ),
      heading(c, 'Saluran tambahan'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: _ntfy, decoration: dec(c, label: 'Topik ntfy', helper: 'Pasang aplikasi ntfy, subscribe topik ini. Pakai nama sulit ditebak.'), onChanged: (v) => s.ntfy = v),
          const SizedBox(height: 10),
          TextField(controller: _tg, keyboardType: TextInputType.number, decoration: dec(c, label: 'Chat ID Telegram', helper: 'Kirim /start ke bot server dulu.'), onChanged: (v) => s.tg = v),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerRight, child: FilledButton.tonal(onPressed: () => _do(s.saveServerNotify()), child: const Text('Simpan'))),
        ]),
      ),
    ]);
  }
}

// ======================= Tes koneksi server =======================
Future<void> showServerCheck(BuildContext c, AppState s) =>
    showModalBottomSheet(context: c, isScrollControlled: true, showDragHandle: true, builder: (_) => _ServerCheck(s));

class _ServerCheck extends StatefulWidget {
  final AppState s;
  const _ServerCheck(this.s);
  @override
  State<_ServerCheck> createState() => _ServerCheckState();
}

class _ServerCheckState extends State<_ServerCheck> {
  List<Check>? _res;

  @override
  void initState() {
    super.initState();
    diagnoseServer(widget.s).then((r) {
      if (mounted) setState(() => _res = r);
    });
  }

  @override
  Widget build(BuildContext c) {
    final ok = _res != null && _res!.every((k) => k.ok || k.title == 'Asisten AI');
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Tes koneksi server', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (_res == null) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())) else CheckList(_res!),
          const SizedBox(height: 12),
          if (_res != null)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(c);
                  if (ok && widget.s.devId.isNotEmpty) widget.s.connect();
                },
                child: Text(ok ? 'Hubungkan sekarang' : 'Tutup'),
              ),
            ),
        ]),
      ),
    );
  }
}
