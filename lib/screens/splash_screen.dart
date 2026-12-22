import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../config/config.dart';
import '../theme/background_linear_gradient.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const _navy = Color(0xFF0B1230);
  static const _blue = Color(0xFF1677F2);
  static const _tagline = Color(0xFF1E2A5A);

  late final AnimationController _introController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  // Slow, gentle floating loop (full cycle ~ 10s).
  late final AnimationController _floatController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );

  late final Animation<double> _textFade = CurvedAnimation(
    parent: _introController,
    curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
  );

  late final Animation<Offset> _imageSlide = Tween<Offset>(
    begin: const Offset(0.35, 0),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.25, 0.75, curve: Curves.easeOutCubic),
    ),
  );

  late final Animation<double> _imageFade = CurvedAnimation(
    parent: _introController,
    curve: const Interval(0.25, 0.75, curve: Curves.easeOut),
  );

  late final Animation<double> _iconsFade = CurvedAnimation(
    parent: _introController,
    curve: const Interval(0.7, 1.0, curve: Curves.easeOut),
  );

  late final Animation<Offset> _float = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(0, -0.015),
  ).animate(
    CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
  );

  @override
  void initState() {
    super.initState();
    _introController.forward().whenComplete(() {
      if (mounted) {
        _floatController.repeat(reverse: true);
      }
    });
    _startUp();
  }

  /// Checks location permission (asking if needed) and then opens Home.
  /// Home is opened whatever the answer is: allowed, denied or denied forever.
  Future<void> _startUp() async {
    // Keep the splash visible for at least this long.
    final minSplash = Future<void>.delayed(const Duration(milliseconds: 2500));

    // Restore a saved login (never throws).
    await AuthService.restoreSession();

    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        // Shows the system permission dialog.
        permission = await Geolocator.requestPermission();
      }
      // `deniedForever` (or any other result) simply continues to Home.
    } catch (_) {
      // Never block the app on a permission error.
    }

    await minSplash;
    if (!mounted) return;

    final home = PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 500),
      pageBuilder: (_, __, ___) => const HomeScreen(),
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
    );
    // An incoming call may already be on top: replace the splash, not the call.
    final splash = ModalRoute.of(context)!;
    if (splash.isCurrent) {
      Navigator.of(context).pushReplacement(home);
    } else {
      Navigator.of(context).replace(oldRoute: splash, newRoute: home);
    }
  }

  @override
  void dispose() {
    _introController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return Scaffold(
      body: PastelBackground(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Wave is part of the splash screen only.
            const CustomPaint(painter: _WavePainter()),
            SafeArea(
          child: Column(
            children: [
              // Reserved space for the future logo. Put your logo widget in
              // [_LogoSlot.child] (e.g. Image.asset('assets/images/logo.png')).
              const _LogoSlot(),
              const Spacer(flex: 1),
              FadeTransition(
                opacity: _textFade,
                child: Column(
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: appName.substring(0, appName.length - 4),
                            style: const TextStyle(color: _navy),
                          ),
                          TextSpan(
                            text: appName.substring(appName.length - 4),
                            style: const TextStyle(color: _blue),
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                        letterSpacing: -1.2,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Your Building. Our Professionals.\nOne Platform.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _tagline,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        height: 1.45,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 1),
              _buildHeroArea(size.width),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: const Alignment(0, 0.35),
                  child: FadeTransition(
                    opacity: _iconsFade,
                    child: const _FeatureChips(),
                  ),
                ),
              ),
            ],
          ),
        ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroArea(double width) {
    final houseWidth = width * 0.92;
    final houseHeight = houseWidth * 0.75; // image is 4:3
    const iconZone = 60.0;

    return SizedBox(
      width: width,
      height: houseHeight + iconZone,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: (width - houseWidth) / 2,
            bottom: 0,
            width: houseWidth,
            height: houseHeight,
            child: FadeTransition(
              opacity: _imageFade,
              child: SlideTransition(
                position: _imageSlide,
                child: SlideTransition(
                  position: _float,
                  child: Image.asset(
                    'assets/images/splash_bottom_house.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
          // Icons hover around the house (positions relative to the hero box).
          _FloatingIcon(
            introOpacity: _iconsFade,
            controller: _floatController,
            phase: 0.0,
            left: width * 0.05,
            top: 70,
            child: const _PlumbingTapIcon(),
          ),
          _FloatingIcon(
            introOpacity: _iconsFade,
            controller: _floatController,
            phase: 0.2,
            left: width * 0.40,
            top: 4,
            child: const Icon(
              Icons.bolt_rounded,
              size: 30,
              color: Color(0xFFFFB400),
            ),
          ),
          _FloatingIcon(
            introOpacity: _iconsFade,
            controller: _floatController,
            phase: 0.4,
            right: width * 0.10,
            top: 40,
            child: const Icon(
              Icons.format_paint_rounded,
              size: 28,
              color: _blue,
            ),
          ),
          _FloatingIcon(
            introOpacity: _iconsFade,
            controller: _floatController,
            phase: 0.6,
            right: width * 0.02,
            top: 128,
            child: const Icon(
              Icons.ac_unit_rounded,
              size: 28,
              color: _blue,
            ),
          ),
        ],
      ),
    );
  }
}

/// White round bubble with a soft shadow that holds an icon and drifts slowly.
class _FloatingIcon extends StatelessWidget {
  const _FloatingIcon({
    required this.introOpacity,
    required this.controller,
    required this.phase,
    required this.child,
    this.left,
    this.right,
    this.top,
  });

  final Animation<double> introOpacity;
  final AnimationController controller;
  final double phase;
  final Widget child;
  final double? left;
  final double? right;
  final double? top;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      right: right,
      top: top,
      child: FadeTransition(
        opacity: introOpacity,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.75, end: 1.0).animate(introOpacity),
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, child) {
              final dy = -4.0 * math.sin(2 * math.pi * (controller.value + phase));
              return Transform.translate(offset: Offset(0, dy), child: child);
            },
            child: Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withAlpha(235),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x261677F2),
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlumbingTapIcon extends StatelessWidget {
  const _PlumbingTapIcon();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 34,
      height: 34,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 0,
            left: 2,
            child: Icon(
              Icons.plumbing_rounded,
              size: 26,
              color: Color(0xFF1677F2),
            ),
          ),
          Positioned(
            bottom: 0,
            right: 4,
            child: Icon(
              Icons.water_drop_rounded,
              size: 14,
              color: Color(0xFF4DA3FF),
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty, reserved area at the top of the splash for a future logo.
class _LogoSlot extends StatelessWidget {
  const _LogoSlot({this.child});

  /// Drop your logo widget here later.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 104,
      child: Center(child: child),
    );
  }
}

/// Three small glassy highlights that fill the space below the house.
class _FeatureChips extends StatelessWidget {
  const _FeatureChips();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _FeatureChip(
              icon: Icons.verified_rounded,
              label: 'Verified\nPros',
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: _FeatureChip(
              icon: Icons.bolt_rounded,
              label: 'Fast\nBooking',
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: _FeatureChip(
              icon: Icons.support_agent_rounded,
              label: '24/7\nSupport',
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(190),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A1677F2),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22, color: const Color(0xFF1677F2)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF1E2A5A),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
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
