import 'package:flutter/material.dart';
import '../theme/background_linear_gradient.dart';

/// Profile page: background theme only for now.
/// Hosted inside [HomeScreen]'s Scaffold, so it has no Scaffold of its own.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PastelBackground();
  }
}
