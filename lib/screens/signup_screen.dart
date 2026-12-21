import 'package:flutter/material.dart';
import '../theme/background_linear_gradient.dart';

/// Signup page: background theme only for now.
class SignupScreen extends StatelessWidget {
  const SignupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: PastelBackground(),
    );
  }
}
