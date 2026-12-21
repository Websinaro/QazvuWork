import 'package:flutter/material.dart';
import '../theme/background_linear_gradient.dart';

/// Login page: background theme only for now.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: PastelBackground(),
    );
  }
}
