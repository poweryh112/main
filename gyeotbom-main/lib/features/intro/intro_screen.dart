import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _animation =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 3000),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) _finish();
        });
    _animation.forward();
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    appState.completeIntro();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: kPaper,
    body: SafeArea(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) {
          final progress = Curves.easeInOut.transform(_animation.value);
          return Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 216,
                      height: 176,
                      child: CustomPaint(
                        painter: _WatchingEyePainter(progress),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      '곁봄',
                      style: TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.bold,
                        color: kGreen,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '언제나 곁에서 살펴볼게요',
                      style: TextStyle(
                        fontSize: 17,
                        color: kInk.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 28,
                right: 28,
                bottom: 24,
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _animation.value,
                        minHeight: 4,
                        backgroundColor: kMint,
                        color: kGreen,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(onPressed: _finish, child: const Text('건너뛰기')),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _WatchingEyePainter extends CustomPainter {
  const _WatchingEyePainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final scale = math.min(size.width / 216, size.height / 176);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);

    final haloPaint = Paint()..color = kMint;
    canvas.drawCircle(Offset.zero, 82, haloPaint);
    final haloLine = Paint()
      ..color = kGreen.withValues(alpha: 0.13)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(Offset.zero, 91, haloLine);

    final eyePath = Path()
      ..moveTo(-69, 0)
      ..cubicTo(-38, -40, 38, -40, 69, 0)
      ..cubicTo(38, 40, -38, 40, -69, 0)
      ..close();
    canvas.drawShadow(eyePath, kDark.withValues(alpha: 0.22), 8, true);
    canvas.drawPath(eyePath, Paint()..color = Colors.white);

    canvas.save();
    final blink = math.max(
      0.10,
      1 - (1 - ((progress - 0.64).abs() / 0.055).clamp(0.0, 1.0)) * 0.88,
    );
    canvas.scale(1, blink);
    canvas.clipPath(eyePath);

    final lookX = math.sin(progress * math.pi * 2) * 13;
    final irisCenter = Offset(lookX, 0);
    canvas.drawCircle(irisCenter, 25, Paint()..color = const Color(0xFF58A985));
    canvas.drawCircle(irisCenter, 18, Paint()..color = kGreen);
    canvas.drawCircle(irisCenter, 10, Paint()..color = kDark);
    canvas.drawCircle(
      irisCenter.translate(-6, -8),
      4.3,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      irisCenter.translate(6, 6),
      2,
      Paint()..color = Colors.white.withValues(alpha: 0.75),
    );
    canvas.restore();

    final lidPaint = Paint()
      ..color = kGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(eyePath, lidPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WatchingEyePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
