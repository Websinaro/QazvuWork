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
                Color(0xFFCFE4FF),
                Color(0xFFEFF3FD),
                Color(0xFFE6EDFF),
                Color(0xFFF3F1FC),
              ],
              stops: [0.0, 0.35, 0.65, 1.0],
            ),
          ),
        ),
        // 2. Soft pink glows
        _glow(const Alignment(1.15, -0.45), const Color(0xFFFFDDF0)),
        _glow(const Alignment(-1.2, 0.95), const Color(0xFFFFDCEF)),
        _glow(const Alignment(1.2, 1.1), const Color(0xFFE9DDFB)),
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

    // 1. Soft translucent back wave (adds depth behind the main wave).
    final back = Path()
      ..moveTo(0, h * 0.775)
      ..cubicTo(w * 0.25, h * 0.765, w * 0.5, h * 0.80, w * 0.75, h * 0.83)
      ..cubicTo(w * 0.88, h * 0.845, w * 0.96, h * 0.80, w, h * 0.765)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      back,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x80CFE3FF), Color(0x00CFE3FF)],
        ).createShader(Rect.fromLTWH(0, h * 0.76, w, h * 0.24)),
    );

    // 2. Bright blue swoosh sweeping up on the right edge.
    final swoosh = Path()
      ..moveTo(w * 0.52, h * 0.838)
      ..cubicTo(w * 0.66, h * 0.865, w * 0.86, h * 0.865, w, h * 0.80)
      ..lineTo(w, h * 0.765)
      ..cubicTo(w * 0.92, h * 0.815, w * 0.76, h * 0.835, w * 0.52, h * 0.838)
      ..close();
    canvas.drawPath(
      swoosh,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x008EC5FF), Color(0xFF8EC5FF), Color(0xFF6DB4FF)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(Rect.fromLTWH(w * 0.5, h * 0.76, w * 0.5, h * 0.11)),
    );

    // 3. Main white wave that fades down into pale blue / pink.
    final main = Path()
      ..moveTo(0, h * 0.800)
      ..cubicTo(w * 0.22, h * 0.785, w * 0.42, h * 0.805, w * 0.60, h * 0.835)
      ..cubicTo(w * 0.76, h * 0.862, w * 0.90, h * 0.855, w, h * 0.815)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      main,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFF1F5FF), Color(0xFFF8EEF8)],
          stops: [0.0, 0.5, 1.0],
        ).createShader(Rect.fromLTWH(0, h * 0.78, w, h * 0.22)),
    );

    // 4. Faint highlight along the crest of the main wave.
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.800)
        ..cubicTo(w * 0.22, h * 0.785, w * 0.42, h * 0.805, w * 0.60, h * 0.835)
        ..cubicTo(w * 0.76, h * 0.862, w * 0.90, h * 0.855, w, h * 0.815),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xB3FFFFFF)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
