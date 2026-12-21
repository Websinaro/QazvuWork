import 'package:flutter/material.dart';
import '../theme/background_linear_gradient.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: PastelBackground(
        child: Center(
          child: Text(
            'Home',
            style: TextStyle(
              color: Color(0xFF0B1230),
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
