import 'package:flutter/material.dart';

class PastelBackground extends StatelessWidget {
  const PastelBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Base linear gradient
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFD6E9FF),
                Color(0xFFF1F3FD),
                Color(0xFFE3EEFF),
                Color(0xFFEEF2FD),
              ],
              stops: [0.0, 0.35, 0.65, 1.0],
            ),
          ),
        ),
        // 2. Soft pink glows
        _glow(const Alignment(1.1, -0.7), const Color(0xFFFFD6EF)),
        _glow(const Alignment(-1.2, 0.95), const Color(0xFFFFDCEF)),
        // 3. Wave at the bottom
        const CustomPaint(painter: _WavePainter()),
        if (child != null) child!,
      ],
    );
  }

  Widget _glow(Alignment center, Color color) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: center,
            radius: 0.9,
            colors: [color, color.withAlpha(0)],
          ),
        ),
      );
}

class _WavePainter extends CustomPainter {
  const _WavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    Path wave(double y) => Path()
      ..moveTo(0, h * y)
      ..cubicTo(w * 0.3, h * (y - 0.07), w * 0.55, h * (y + 0.01),
          w * 0.72, h * (y + 0.03))
      ..cubicTo(w * 0.85, h * (y + 0.045), w * 0.94, h * y,
          w, h * (y - 0.03))
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(wave(0.81), Paint()..color = const Color(0x66A9CCFF));

    canvas.drawPath(
      wave(0.83),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF4F7FF), Color(0xFFE6EEFF)],
        ).createShader(Rect.fromLTWH(0, h * 0.75, w, h * 0.25)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
