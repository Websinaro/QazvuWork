import 'package:flutter/material.dart';
import '../config/config.dart';
import '../theme/background_linear_gradient.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  late final AnimationController _floatController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  // 0.0 -> 0.4: text fades in
  late final Animation<double> _textFade = CurvedAnimation(
    parent: _introController,
    curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
  );

  // 0.25 -> 0.75: image slides from right to center + fades in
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

  // 0.7 -> 1.0: icons fade & pop in after image settles
  late final Animation<double> _iconsFade = CurvedAnimation(
    parent: _introController,
    curve: const Interval(0.7, 1.0, curve: Curves.easeOut),
  );

  late final Animation<Offset> _float = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(0, -0.06),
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
  }

  @override
  void dispose() {
    _introController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PastelBackground(
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Space reserved for your future logo and animation
                const SizedBox(height: 160),
                FadeTransition(
                  opacity: _textFade,
                  child: Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(5),
                        child: Text(
                          appName, // change to AppConfig.appName if defined on a class
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          'Your Building. Our Professionals. One Platform.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        FadeTransition(
                          opacity: _imageFade,
                          child: SlideTransition(
                            position: _imageSlide,
                            child: SlideTransition(
                              position: _float,
                              child: Transform.scale(
                                scale: 1.15,
                                child: Image.asset(
                                  'assets/images/splash_bottom_house.png',
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  errorBuilder: (_, __, ___) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ),
                        ),
                        _FloatingIcon(
                          introOpacity: _iconsFade,
                          controller: _floatController,
                          phase: 0.0,
                          left: 36,
                          top: 28,
                          child: const _PlumbingTapIcon(),
                        ),
                        _FloatingIcon(
                          introOpacity: _iconsFade,
                          controller: _floatController,
                          phase: 0.25,
                          right: 42,
                          top: 44,
                          child: const Icon(
                            Icons.format_paint_rounded,
                            size: 32,
                            color: Colors.black87,
                          ),
                        ),
                        _FloatingIcon(
                          introOpacity: _iconsFade,
                          controller: _floatController,
                          phase: 0.5,
                          left: 68,
                          bottom: 64,
                          child: const Icon(
                            Icons.bolt_rounded,
                            size: 34,
                            color: Colors.black87,
                          ),
                        ),
                        _FloatingIcon(
                          introOpacity: _iconsFade,
                          controller: _floatController,
                          phase: 0.75,
                          right: 54,
                          bottom: 52,
                          child: const Icon(
                            Icons.ac_unit_rounded,
                            size: 32,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingIcon extends StatelessWidget {
  const _FloatingIcon({
    required this.introOpacity,
    required this.controller,
    required this.phase,
    required this.child,
    this.left,
    this.right,
    this.top,
    this.bottom,
  });

  final Animation<double> introOpacity;
  final AnimationController controller;
  final double phase;
  final Widget child;
  final double? left;
  final double? right;
  final double? top;
  final double? bottom;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      child: FadeTransition(
        opacity: introOpacity,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.75, end: 1.0).animate(introOpacity),
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, child) {
              final t = (controller.value + phase) % 1.0;
              final dy = -6.0 * (0.5 - (t - 0.5).abs() * 2.0);
              return Transform.translate(
                offset: Offset(0, dy),
                child: child,
              );
            },
            child: child,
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
      width: 40,
      height: 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 0,
            child: Icon(
              Icons.plumbing_rounded,
              size: 28,
              color: Colors.black87,
            ),
          ),
          Positioned(
            bottom: 0,
            right: 4,
            child: Icon(
              Icons.water_drop_rounded,
              size: 16,
              color: Colors.blue,
            ),
          ),
        ],
      ),
    );
  }
}
