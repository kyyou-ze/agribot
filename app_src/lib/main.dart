import 'dart:async';
import 'package:flutter/material.dart';
import 'ai_page.dart';
import 'akar_siaga_splash.dart';
import 'home.dart';
import 'pages.dart';
import 'settings.dart';
import 'state.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final s = AppState();
  // Tampilkan Flutter lebih dulu; inisialisasi berjalan di belakang splash.
  runApp(AkarSiagaApp(s));
  unawaited(s.boot());
}

class AkarSiagaApp extends StatelessWidget {
  final AppState s;
  const AkarSiagaApp(this.s, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final p = palettes[s.paletteIdx % palettes.length];
          return MaterialApp(
            title: 'Akar Siaga',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(p, Brightness.light),
            darkTheme: buildTheme(p, Brightness.dark),
            themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][s.themeIdx % 3],
            home: SplashGate(s),
          );
        },
      );
}

/// Splash animasi dulu, lalu aplikasi.
class SplashGate extends StatefulWidget {
  final AppState s;
  const SplashGate(this.s, {super.key});
  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _animDone = false;
  bool _timeout = false;
  Timer? _timeoutTimer;

  @override
  void initState() {
    super.initState();
    // Jangan biarkan layar putih/splash selamanya bila init macet.
    _timeoutTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _timeout = true);
    });
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    if (s.bootError != null) {
      return _BootErrorPage(message: '${s.bootError}\n\nTahap: ${s.bootStage}');
    }
    if (_timeout && s.booting) {
      return _BootErrorPage(
        message: 'Aplikasi masih memuat setelah 10 detik.\n\n'
            'Tahap terakhir: ${s.bootStage}',
      );
    }
    final ready = _animDone && !s.booting;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: ready
          ? Shell(s, key: const ValueKey('shell'))
          : AkarSiagaSplash(
              key: const ValueKey('splash'),
              onFinished: () {
                if (mounted && !_animDone) setState(() => _animDone = true);
              },
            ),
    );
  }
}

/// Ditampilkan bila inisialisasi aplikasi gagal, agar tidak cuma layar putih.
class _BootErrorPage extends StatelessWidget {
  final String message;
  const _BootErrorPage({required this.message});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.error_outline, size: 56, color: Colors.redAccent),
                const SizedBox(height: 16),
                const Text(
                  'Gagal memulai Akar Siaga',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Tutup lalu buka lagi aplikasinya. Bila tetap muncul pesan ini, '
                  'screenshot layar ini dan kirim ke pengembang.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
}

class Shell extends StatefulWidget {
  final AppState s;
  const Shell(this.s, {super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _i = 0;
  StreamSubscription<String>? _toast;
  AppState get s => widget.s;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _toast = s.toasts.listen((m) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _clip());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _toast?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _clip();
  }

  /// Kode sambung di clipboard terdeteksi otomatis (mis. baru disalin dari log server).
  Future<void> _clip() async {
    final code = await s.clipboardCode();
    if (code == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Kode sambung terdeteksi'),
        content: const Text('Pakai kode dari clipboard untuk menghubungkan aplikasi ke server kamu?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Abaikan')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Pakai')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = s.applyPairCode(code);
    final pick = err ?? await s.autoSelectDevice();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pick ?? 'Server terhubung. Alat: ${s.devId}')));
    if (err == null && s.devId.isNotEmpty) s.connect();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final cs = Theme.of(context).colorScheme;
          if (s.pendingPrompt != null && _i != 2) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _i = 2);
            });
          }
          return Scaffold(
            body: SafeArea(
              child: IndexedStack(index: _i, children: [
                HomePage(s, () => setState(() => _i = 4), () => setState(() => _i = 2)),
                SchedulePage(s),
                AiView(s),
                HistoryPage(s, (p) {
                  s.askAi(p);
                  setState(() => _i = 2);
                }),
                SettingsPage(s),
              ]),
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _i,
              onDestinationSelected: (v) => setState(() => _i = v),
              destinations: [
                const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
                const NavigationDestination(icon: Icon(Icons.schedule_outlined), selectedIcon: Icon(Icons.schedule), label: 'Jadwal'),
                NavigationDestination(
                  icon: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: cs.primaryContainer, shape: BoxShape.circle), child: Icon(Icons.auto_awesome, color: cs.onPrimaryContainer)),
                  selectedIcon: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle), child: Icon(Icons.auto_awesome, color: cs.onPrimary)),
                  label: 'AI',
                ),
                const NavigationDestination(icon: Icon(Icons.show_chart), selectedIcon: Icon(Icons.show_chart), label: 'Riwayat'),
                const NavigationDestination(icon: Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune), label: 'Setelan'),
              ],
            ),
          );
        },
      );
}
