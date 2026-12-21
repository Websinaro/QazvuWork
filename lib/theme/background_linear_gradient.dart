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
