import 'package:flutter/material.dart';
import '../components/nav_bar.dart';
import '../services/push_service.dart';
import 'booking_screen.dart';
import 'connect_screen.dart';
import 'home/home_content.dart';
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

  @override
  void initState() {
    super.initState();
    PushService.openTab.addListener(_openRequestedTab);
    _openRequestedTab();
  }

  @override
  void dispose() {
    PushService.openTab.removeListener(_openRequestedTab);
    super.dispose();
  }

  void _openRequestedTab() {
    final tab = PushService.openTab.value;
    if (tab == null) return;
    PushService.openTab.value = null;
    setState(() => _selectedIndex = tab);
  }

  Widget _pageFor(int index) {
    switch (index) {
      case 1:
        return const ConnectScreen();
      case 2:
        return BookingScreen(
          onOpenTab: (i) => setState(() => _selectedIndex = i),
        );
      case 3:
        return const ProfileScreen();
      default:
        return HomeContent(
          onOpenTab: (i) => setState(() => _selectedIndex = i),
        );
    }
  }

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
          child: _pageFor(_selectedIndex),
        ),
      ),
      bottomNavigationBar: buildFluidGlassNavBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
      ),
    );
  }
}
