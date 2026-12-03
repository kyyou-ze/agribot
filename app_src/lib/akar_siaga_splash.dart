import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Splash screen animasi untuk Akar Siaga.
/// Pakai: AkarSiagaSplash(onFinished: () { Navigator...; })
class AkarSiagaSplash extends StatefulWidget {
  const AkarSiagaSplash({super.key, this.onFinished});
  final VoidCallback? onFinished;

  @override
  State<AkarSiagaSplash> createState() => _AkarSiagaSplashState();
}

class _AkarSiagaSplashState extends State<AkarSiagaSplash>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  )..forward();
  late final AnimationController _water = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();
  Timer? _fallbackTimer;

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) widget.onFinished?.call();
      }
    });
    // Fallback: pastikan tidak stuck lebih dari 3.5 detik
    _fallbackTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) widget.onFinished?.call();
    });
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    _intro.dispose();
    _water.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const deepGreen = Color(0xFF3A7645);
    const leafGreen = Color(0xFF4C8B55);
    const paleGreen = Color(0xFFACF1B9);

    return Scaffold(
      backgroundColor: deepGreen,
      body: SafeArea(
        child: Center(
          child: AnimatedBuilder(
            animation: Listenable.merge([_intro, _water]),
            builder: (context, _) {
              final reveal = Curves.easeOutCubic.transform(_intro.value);
              final scale = 0.88 + 0.12 * Curves.easeOutBack.transform(
                (_intro.value / .72).clamp(0.0, 1.0),
              );
              final titleOpacity = ((_intro.value - .58) / .28).clamp(0.0, 1.0);

              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: math.min(MediaQuery.sizeOf(context).width * .78, 340),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Transform.scale(
                        scale: scale,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Logo vector asli: path dan warna berasal dari XML.
                            ClipRect(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                heightFactor: reveal,
                                child: SvgPicture.asset(
                                  'assets/akar_siaga.svg',
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            // Gerak air: tetes kecil turun menuju area meter,
                            // lalu membentuk riak. Tidak memakai neon/glow.
                            Positioned.fill(
                              child: CustomPaint(
                                painter: WaterMeterPainter(_water.value),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Opacity(
                    opacity: titleOpacity,
                    child: Transform.translate(
                      offset: Offset(0, 12 * (1 - titleOpacity)),
                      child: Column(
                        children: [
                          const Text(
                            'AKAR SIAGA',
                            style: TextStyle(
                              color: paleGreen,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 4.2,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 42,
                            height: 3,
                            decoration: BoxDecoration(
                              color: leafGreen,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class WaterMeterPainter extends CustomPainter {
  WaterMeterPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    // Posisi animasi diarahkan ke bagian atas-tengah lambang.
    // Overlay dibuat tipis agar bentuk logo asli tetap terbaca.
    final center = Offset(size.width * .50, size.height * .255);
    final travel = (progress < .52) ? progress / .52 : 1.0;
    final dropY = center.dy - 24 + 25 * Curves.easeIn.transform(travel);
    final fade = progress < .52
        ? (1 - progress / .52).clamp(0.0, 1.0)
        : 0.0;

    final dropPaint = Paint()..color = const Color(0xFFACF1B9).withOpacity(fade);
    final dropPath = Path()
      ..moveTo(center.dx, dropY - 9)
      ..cubicTo(center.dx - 3, dropY - 3, center.dx - 7, dropY + 2,
          center.dx - 7, dropY + 5)
      ..arcToPoint(Offset(center.dx + 7, dropY + 5),
          radius: const Radius.circular(7), clockwise: true)
      ..cubicTo(center.dx + 7, dropY + 2, center.dx + 3, dropY - 3,
          center.dx, dropY - 9)
      ..close();
    canvas.drawPath(dropPath, dropPaint);

    if (progress >= .52) {
      final rippleProgress = (progress - .52) / .48;
      final ripplePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = const Color(0xFFACF1B9).withOpacity(
          (1 - rippleProgress).clamp(0.0, .65),
        );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 7),
          width: 10 + 24 * rippleProgress,
          height: 4 + 7 * rippleProgress,
        ),
        ripplePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WaterMeterPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
