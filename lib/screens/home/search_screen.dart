import 'package:flutter/material.dart';

import '../../components/auth_widgets.dart' show AuthBackButton;
import '../../models/service_category.dart';
import '../../models/worker.dart';
import '../../services/location_service.dart';
import '../../theme/background_linear_gradient.dart';
import '../../services/backend.dart';
import 'home_ui.dart';
import 'worker_screen.dart';
import 'service_workers_screen.dart';
import '../notifications_screen.dart';

/// Searches workers, services and app settings.
/// Tab indexes for [onOpenTab]: 0 Home, 1 Connect, 2 Booking, 3 Profile.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.workers,
    required this.onOpenTab,
  });

  final List<Worker> workers;
  final ValueChanged<int> onOpenTab;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _Hit {
  const _Hit({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _matches(String text) => text.toLowerCase().contains(_query);

  /// Closes the search page, then runs [action] on the page underneath.
  void _go(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  List<_Hit> _serviceHits(BuildContext context) {
    final navigator = Navigator.of(context);
    return [
      for (final s in Backend.cachedServices)
        if (_matches(s.name) || _matches(s.keywords))
          _Hit(
            title: s.name,
            subtitle: 'Service',
            icon: s.icon,
            color: s.color,
            onTap: () => navigator.pushReplacement(MaterialPageRoute<void>(
                builder: (_) =>
                    ServiceWorkersScreen(s, onOpenTab: widget.onOpenTab))),
          ),
    ];
  }

  List<_Hit> _workerHits(BuildContext context) {
    final navigator = Navigator.of(context);
    return [
      for (final w in widget.workers)
        if (_matches(w.name) || _matches(w.trade))
          _Hit(
            title: w.name,
            subtitle: [w.trade, if (w.distanceLabel != null) w.distanceLabel!]
                .join('  •  '),
            icon: Icons.person_rounded,
            color: HomeColors.blue,
            // Replaces the search page with the worker page.
            onTap: () => navigator.pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) =>
                    WorkerScreen(worker: w, onOpenTab: widget.onOpenTab),
              ),
            ),
          ),
    ];
  }

  List<_Hit> _settingHits(BuildContext context) {
    final all = <(_Hit, String)>[
      (
        _Hit(
          title: 'Profile',
          subtitle: 'Account, login and sign up',
          icon: Icons.account_circle_rounded,
          color: const Color(0xFF6B7BF0),
          onTap: () => _go(() => widget.onOpenTab(3)),
        ),
        'account login sign up password',
      ),
      (
        _Hit(
          title: 'Bookings',
          subtitle: 'Your service bookings',
          icon: Icons.calendar_month_rounded,
          color: const Color(0xFF1677F2),
          onTap: () => _go(() => widget.onOpenTab(2)),
        ),
        'booking orders history appointments',
      ),
      (
        _Hit(
          title: 'Connect',
          subtitle: 'Chats and offers from workers',
          icon: Icons.forum_rounded,
          color: const Color(0xFF12A594),
          onTap: () => _go(() => widget.onOpenTab(1)),
        ),
        'messages chat offers',
      ),
      (
        _Hit(
          title: 'Notifications',
          subtitle: 'Offers and reminders',
          icon: Icons.notifications_rounded,
          color: const Color(0xFFF5A300),
          onTap: () {
            final navigator = Navigator.of(context);
            if (!requireLogin(context)) return;
            navigator.pushReplacement(MaterialPageRoute<void>(
                builder: (_) =>
                    NotificationsScreen(onOpenTab: widget.onOpenTab)));
          },
        ),
        'alerts reminders',
      ),
      (
        _Hit(
          title: 'Location settings',
          subtitle: 'Turn on GPS to see workers near you',
          icon: Icons.location_on_rounded,
          color: const Color(0xFFD9573B),
          onTap: () => _go(() => LocationService.openLocationSettings()),
        ),
        'gps address area nearby',
      ),
      (
        _Hit(
          title: 'App permissions',
          subtitle: 'Location, notifications and more',
          icon: Icons.settings_rounded,
          color: const Color(0xFF5B7C99),
          onTap: () => _go(() => LocationService.openAppSettings()),
        ),
        'permission settings privacy',
      ),
    ];
    return [
      for (final (hit, words) in all)
        if (_matches(hit.title) || _matches(words)) hit,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final searching = _query.isNotEmpty;
    final sections = searching
        ? <(String, List<_Hit>)>[
            ('Services', _serviceHits(context)),
            ('Workers', _workerHits(context)),
            ('Settings', _settingHits(context)),
          ].where((s) => s.$2.isNotEmpty).toList()
        : <(String, List<_Hit>)>[];

    return Scaffold(
      body: PastelBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Row(
                  children: [
                    const AuthBackButton(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        height: 52,
                        decoration: homeCardDecoration(radius: 26),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            const Icon(Icons.search_rounded,
                                color: HomeColors.navy),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _controller,
                                autofocus: true,
                                textInputAction: TextInputAction.search,
                                onChanged: (v) => setState(
                                    () => _query = v.trim().toLowerCase()),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'Search workers, services, settings',
                                  hintStyle:
                                      TextStyle(color: HomeColors.muted),
                                ),
                                style: const TextStyle(
                                  color: HomeColors.navy,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            if (searching)
                              GestureDetector(
                                onTap: () {
                                  _controller.clear();
                                  setState(() => _query = '');
                                },
                                child: const Icon(Icons.close_rounded,
                                    color: HomeColors.muted),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: !searching
                    ? const _Hint(
                        text: 'Type a service, a worker\'s name or a setting.')
                    : sections.isEmpty
                        ? _Hint(text: 'No results for "${_controller.text.trim()}"')
                        : ListView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                            children: [
                              for (final section in sections) ...[
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(4, 12, 0, 8),
                                  child: Text(
                                    section.$1,
                                    style: const TextStyle(
                                      color: HomeColors.muted,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                for (final hit in section.$2)
                                  _HitTile(hit: hit),
                              ],
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: HomeColors.muted, fontSize: 15),
        ),
      ),
    );
  }
}

class _HitTile extends StatelessWidget {
  const _HitTile({required this.hit});

  final _Hit hit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: hit.onTap,
          child: Ink(
            decoration: homeCardDecoration(radius: 18),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hit.color.withValues(alpha: 0.14),
                  ),
                  child: Icon(hit.icon, color: hit.color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hit.title,
                        style: const TextStyle(
                          color: HomeColors.navy,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hit.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: HomeColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: HomeColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
