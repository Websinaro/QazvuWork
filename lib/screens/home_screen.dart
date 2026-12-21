import 'package:flutter/material.dart';
import '../components/nav_bar.dart';
import '../theme/background_linear_gradient.dart';
import 'booking_screen.dart';
import 'connect_screen.dart';
import 'profile_screen.dart';

/// Main shell. Home (index 0) is the default tab; the fluid nav bar switches
/// between Home, Connect, Booking and Profile.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  static const _pages = <Widget>[
    _HomeContent(),
    ConnectScreen(),
    BookingScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: KeyedSubtree(
          key: ValueKey<int>(_selectedIndex),
          child: _pages[_selectedIndex],
        ),
      ),
      bottomNavigationBar: buildFluidGlassNavBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
      ),
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent();

  @override
  Widget build(BuildContext context) {
    return const PastelBackground(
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
    );
  }
}
