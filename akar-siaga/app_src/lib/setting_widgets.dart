import 'package:flutter/material.dart';
import 'diag.dart';

/// Slider yang tidak "mental balik": nilai tampilan dipegang lokal sampai pengguna melepas jari.
class SliderSet extends StatefulWidget {
  final String title, unit;
  final int value, min, max;
  final bool enabled;
  final ValueChanged<int> onSave;
  final String Function(int)? fmt;
  final String? help;
  const SliderSet({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.onSave,
    this.unit = '',
    this.enabled = true,
    this.fmt,
    this.help,
  });
  @override
  State<SliderSet> createState() => _SliderSetState();
}

class _SliderSetState extends State<SliderSet> {
  late double _v;
  bool _drag = false;

  @override
  void initState() {
    super.initState();
    _v = widget.value.toDouble();
  }

  @override
  void didUpdateWidget(SliderSet o) {
    super.didUpdateWidget(o);
    if (!_drag) _v = widget.value.toDouble();
  }

  @override
  Widget build(BuildContext c) {
    final r = _v.round();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(widget.title)),
        Text(widget.fmt != null ? widget.fmt!(r) : '$r${widget.unit}', style: const TextStyle(fontWeight: FontWeight.w700)),
      ]),
      Slider(
        value: _v.clamp(widget.min.toDouble(), widget.max.toDouble()).toDouble(),
        min: widget.min.toDouble(),
        max: widget.max.toDouble(),
        divisions: widget.max - widget.min,
        onChanged: widget.enabled
            ? (x) => setState(() {
                  _v = x;
                  _drag = true;
                })
            : null,
        onChangeEnd: (x) {
          _drag = false;
          widget.onSave(x.round());
        },
      ),
      if (widget.help != null) Text(widget.help!, style: Theme.of(c).textTheme.bodySmall),
      const SizedBox(height: 6),
    ]);
  }
}

Widget swTile(String title, bool v, ValueChanged<bool>? f, {String? subtitle}) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      value: v,
      onChanged: f,
    );

/// Halaman anak pengaturan yang seragam.
Widget subPage(BuildContext c, String title, List<Widget> children) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: children)),
    );

/// Daftar hasil pemeriksaan (centang hijau / silang merah + penjelasan).
class CheckList extends StatelessWidget {
  final List<Check> checks;
  const CheckList(this.checks, {super.key});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final k in checks)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(k.ok ? Icons.check_circle : Icons.error, size: 20, color: k.ok ? cs.primary : cs.error),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (k.detail.isNotEmpty) Text(k.detail, style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ]),
        ),
    ]);
  }
}
