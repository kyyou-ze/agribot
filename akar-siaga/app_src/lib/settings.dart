import 'package:flutter/material.dart';
import 'home.dart';
import 'push/push_service.dart';
import 'setting_widgets.dart';
import 'settings_pages.dart';
import 'state.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsPage extends StatefulWidget {
  final AppState s;
  const SettingsPage(this.s, {super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _url = TextEditingController(text: widget.s.serverUrl), _key = TextEditingController(text: widget.s.apiKey);
  AppState get s => widget.s;

  @override
  void initState() {
    super.initState();
    s.loadSim();
    s.loadServerNotify();
  }

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  void _go(Widget p) => Navigator.push(context, MaterialPageRoute(builder: (_) => p));

  Widget _nav(IconData i, String t, String sub, VoidCallback f) => ListTile(
        leading: Icon(i),
        title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(sub),
        trailing: const Icon(Icons.chevron_right),
        onTap: f,
      );

  @override
  Widget build(BuildContext c) {
    final cs = Theme.of(c).colorScheme, tt = Theme.of(c).textTheme;
    final modeHelp = {
      ConnMode.auto: 'Mencoba Wi-Fi (satu jaringan) dulu, lalu otomatis pindah ke Cloud.',
      ConnMode.lan: 'Hanya lewat WiFi yang sama dengan alat. Tanpa internet.',
      ConnMode.cloud: 'Lewat internet dari mana saja, memakai server kamu.',
    }[s.mode]!;

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
      Padding(padding: const EdgeInsets.fromLTRB(6, 4, 6, 4), child: Text('Setelan', style: tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.5))),

      heading(c, 'Alat'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 48, height: 48, decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(16)), child: Icon(Icons.eco, color: cs.onPrimaryContainer)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.usingSim ? 'Alat uji (simulator)' : s.cfgStr('name', 'Akar Siaga'), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(s.connected ? (s.online ? 'Online via ${netNames[s.via]}' : 'Alat offline') : s.status, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant), maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: s.connected ? OutlinedButton(onPressed: s.disconnect, child: const Text('Putus')) : FilledButton(onPressed: s.busy ? null : s.connect, child: const Text('Hubungkan'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton.tonal(onPressed: () => openSetup(c, s), child: const Text('Pasang alat baru'))),
          ]),
        ]),
      ),

      heading(c, 'Server'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: _url, keyboardType: TextInputType.url, decoration: dec(c, label: 'Alamat server', hint: 'https://akar.domainmu.com')),
          const SizedBox(height: 10),
          TextField(controller: _key, obscureText: true, decoration: dec(c, label: 'Kunci API')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton(
                onPressed: () {
                  s.saveNet(s.ssid, s.pass, _url.text.trim(), _key.text.trim(), s.devId);
                  showServerCheck(c, s);
                },
                child: const Text('Simpan & tes'),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () async {
                final m = await s.pasteCode();
                if (mounted) {
                  setState(() {
                    _url.text = s.serverUrl;
                    _key.text = s.apiKey;
                  });
                  _snack(m);
                }
              },
              child: const Text('Tempel kode'),
            ),
          ]),
          const SizedBox(height: 6),
          Text(s.serverReady ? 'Server: ${s.serverHost} - ${s.devId.isEmpty ? 'alat belum dipilih' : 'alat ${s.devId}'}' : 'Isi alamat dan kunci server (sama dengan API_KEY di server).', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const Divider(height: 28),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ConnMode>(
              showSelectedIcon: false,
              segments: [for (final m in ConnMode.values) ButtonSegment(value: m, label: Text(modeNames[m]!))],
              selected: {s.mode},
              onSelectionChanged: (v) => s.setMode(v.first),
            ),
          ),
          const SizedBox(height: 8),
          Text(modeHelp, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          if (s.simEnabled) ...[
            const Divider(height: 24),
            swTile('Pakai alat uji (simulator)', s.usingSim, (v) async {
              final m = await s.setUseSim(v);
              if (m != null && mounted) _snack(m);
            }, subtitle: 'Alat virtual di server untuk mencoba semua fitur.'),
          ],
        ]),
      ),

      heading(c, 'Notifikasi'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          swTile('Tangki air habis / hampir habis', s.nWater, (v) => s.setNotif(w: v)),
          swTile('Penyiraman selesai', s.nPump, (v) => s.setNotif(p: v)),
          swTile('Tanah kering, sensor atau selang bermasalah', s.nDry, (v) => s.setNotif(d: v)),
          swTile('Alat offline / koneksi terputus', s.nConn, (v) => s.setNotif(c: v)),
          swTile('Ringkasan harian', s.dailyHour >= 0, (v) => s.setDaily(v ? 7 : -1)),
          if (s.dailyHour >= 0) SliderSet(title: 'Dikirim jam', value: s.dailyHour, min: 0, max: 23, fmt: (v) => '${two(v)}:00', onSave: s.setDaily),
          if (pushAvailable) swTile('Terima push di HP ini', s.pushOn, (v) async {
            final m = await s.registerPush(enable: v);
            if (mounted) _snack(m);
          }),
          const SizedBox(height: 6),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(icon: const Icon(Icons.notifications_active_outlined, size: 18), label: const Text('Cek & tes notifikasi'), onPressed: () => _go(PushDiagPage(s)))),
        ]),
      ),

      heading(c, 'Tampilan'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < palettes.length; i++)
              ChoiceChip(avatar: CircleAvatar(backgroundColor: palettes[i].seed, radius: 8), label: Text(palettes[i].name), selected: s.paletteIdx == i, onSelected: (_) => s.setPalette(i)),
          ]),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: 0, label: Text('Sistem')), ButtonSegment(value: 1, label: Text('Terang')), ButtonSegment(value: 2, label: Text('Gelap'))],
              selected: {s.themeIdx},
              onSelectionChanged: (v) => s.setTheme(v.first),
            ),
          ),
        ]),
      ),

      heading(c, 'Lainnya'),
      Panel(
        padding: EdgeInsets.zero,
        child: Column(children: [
          _nav(Icons.water_drop_outlined, 'Penyiraman pintar', 'Batas harian, jam larangan, cuaca panas, tangki', () => _go(SprinklerPage(s))),
          _nav(Icons.sensors, 'Sensor & alarm', 'Buzzer, float switch, DHT, kalibrasi', () => _go(SensorPage(s))),
          _nav(Icons.memory, 'Alat & perawatan', 'Kesehatan, nama, sandi, restart, reset', () => _go(DevicePage(s))),
          if (s.simEnabled) _nav(Icons.science_outlined, 'Uji (simulator)', 'Picu kejadian pada alat virtual', () => _go(SimPage(s))),
          _nav(Icons.delete_outline, 'Hapus riwayat di HP', 'Grafik dan daftar kejadian', () async {
            final ok = await showDialog<bool>(
              context: c,
              builder: (d) => AlertDialog(title: const Text('Hapus riwayat?'), content: const Text('Grafik dan daftar kejadian di HP dihapus.'), actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
                FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Hapus')),
              ]),
            );
            if (ok == true) s.clearHistory();
          }),
        ]),
      ),
      Center(child: Text('Akar Siaga v6.0 - Persimanu 2 Jawa Tengah', style: tt.bodySmall)),
    ]);
  }
}
