import 'package:flutter/material.dart';
import '../theme/background_linear_gradient.dart';

/// Connect page: background theme only for now.
/// Hosted inside [HomeScreen]'s Scaffold, so it has no Scaffold of its own.
class ConnectScreen extends StatelessWidget {
  const ConnectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PastelBackground();
  }
}
