import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Call this directly inside any Scaffold's `bottomNavigationBar:` in 1-2 lines.
Widget buildFluidGlassNavBar({
  required int currentIndex,
  required ValueChanged<int> onTap,
}) {
  return FluidGlassNavBar(
    currentIndex: currentIndex,
    onTap: onTap,
  );
}

class FluidGlassNavBar extends StatefulWidget {
  const FluidGlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  State<FluidGlassNavBar> createState() => _FluidGlassNavBarState();
}

class _FluidGlassNavBarState extends State<FluidGlassNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _springController;
  late double _fromIndex;
  late double _toIndex;

  static const _items = [
    _NavItem('Home', Icons.home_rounded),
    _NavItem('Connect', Icons.forum_rounded),
    _NavItem('Booking', Icons.calendar_month_rounded),
    _NavItem('Profile', Icons.person_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _fromIndex = widget.currentIndex.toDouble();
    _toIndex = _fromIndex;
    _springController = AnimationController.unbounded(vsync: this)
      ..value = _fromIndex;
  }

  @override
  void didUpdateWidget(covariant FluidGlassNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _fromIndex = _springController.value;
      _toIndex = widget.currentIndex.toDouble();

      const spring = SpringDescription(
        mass: 1.0,
        stiffness: 260,
        damping: 20,
      );
      _springController.animateWith(
        SpringSimulation(spring, _fromIndex, _toIndex, 0),
      );
    }
  }

  @override
  void dispose() {
    _springController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            const height = 74.0;
            const padding = 6.0;
            final innerWidth = constraints.maxWidth - (padding * 2);
            final slotWidth = innerWidth / _items.length;
            final bubbleSize = height - (padding * 2);

            return Container(
              height: height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height / 2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0B63F6).withValues(alpha: 0.14),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(height / 2),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                  child: Container(
                    padding: const EdgeInsets.all(padding),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(height / 2),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withValues(alpha: 0.78),
                          const Color(0xFFEAF3FF).withValues(alpha: 0.58),
                        ],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.9),
                        width: 1.2,
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        AnimatedBuilder(
                          animation: _springController,
                          builder: (context, _) {
                            final pos = _springController.value.clamp(
                              0.0,
                              (_items.length - 1).toDouble(),
                            );
                            final velocity = (_toIndex - pos).abs();
                            final stretch = (velocity * 0.14).clamp(0.0, 0.22);
                            final left = pos * slotWidth +
                                (slotWidth - bubbleSize) / 2;

                            return Positioned(
                              left: left - (bubbleSize * stretch * 0.5),
                              child: Transform.scale(
                                scaleX: 1.0 + stretch,
                                scaleY: 1.0 - (stretch * 0.35),
                                child: Container(
                                  width: bubbleSize,
                                  height: bubbleSize,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const RadialGradient(
                                      center: Alignment(-0.35, -0.4),
                                      radius: 1.15,
                                      colors: [
                                        Color(0xFF56A4FF),
                                        Color(0xFF0A66FF),
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0A66FF)
                                            .withValues(alpha: 0.35),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.65),
                                      width: 1,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        Row(
                          children: List.generate(_items.length, (index) {
                            final item = _items[index];
                            final isSelected = index == widget.currentIndex;

                            return Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => widget.onTap(index),
                                child: AnimatedScale(
                                  scale: isSelected ? 1.06 : 0.96,
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOutBack,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        item.icon,
                                        size: 24,
                                        color: isSelected
                                            ? Colors.white
                                            : const Color(0xFF2B5B9E)
                                                .withValues(alpha: 0.8),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: isSelected
                                              ? Colors.white
                                              : const Color(0xFF2B5B9E)
                                                  .withValues(alpha: 0.85),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);
  final String label;
  final IconData icon;
}
