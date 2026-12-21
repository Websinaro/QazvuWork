import 'package:flutter/material.dart';

/// Reserved space for the app logo. Pass your logo later, e.g.
/// `LogoSlot(child: Image.asset('assets/images/logo.png'))`.
class LogoSlot extends StatelessWidget {
  const LogoSlot({super.key, this.height = 120, this.child});

  final double height;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: height, child: Center(child: child));
  }
}
