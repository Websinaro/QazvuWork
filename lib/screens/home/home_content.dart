import 'package:flutter/material.dart';

import '../../models/service_category.dart';
import '../../models/worker.dart';
import '../../services/auth_service.dart';
import '../../services/notification_center.dart';
import '../notifications_screen.dart';
import 'service_workers_screen.dart';
import '../../services/backend.dart';
import '../../theme/background_linear_gradient.dart';
import 'all_services_screen.dart';
import 'home_ui.dart';
import 'promo_banner.dart';
import 'search_screen.dart';
import 'service_tile.dart';
import 'worker_card.dart';
import 'worker_screen.dart';

/// Home tab. Lives inside [HomeScreen]'s Scaffold (which owns the nav bar).
/// [onOpenTab] lets the search page jump to another tab.
class HomeContent extends StatefulWidget {
  const HomeContent({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  State<HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<HomeContent> {
  List<Worker>? _workers;
  List<ServiceCategory>? _services;
  Map<String, dynamic>? _banner;
  bool _workersFailed = false;
  bool _servicesFailed = false;

  @override
  void initState() {
    super.initState();
    AuthService.isLoggedIn.addListener(Backend.loadUser);
    _load();
  }

  @override
  void dispose() {
    AuthService.isLoggedIn.removeListener(Backend.loadUser);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _workersFailed = _servicesFailed = false);
    await Future.wait([
      Backend.loadUser(),
      _fetch(Backend.services(), (v) => _services = v,
          () => _servicesFailed = true),
      _fetch(Backend.nearbyWorkers(), (v) => _workers = v,
          () => _workersFailed = true),
      _fetch(Backend.banner(), (v) => _banner = v, () => _banner = null),
    ]);
  }

  Future<void> _fetch<T>(
      Future<T> request, void Function(T) ok, VoidCallback failed) async {
    try {
      final value = await request;
      if (mounted) setState(() => ok(value));
    } catch (_) {
      if (mounted) setState(failed);
    }
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SearchScreen(
          workers: _workers ?? const [],
          onOpenTab: widget.onOpenTab,
        ),
      ),
    );
  }

  void _openAllServices() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
          builder: (_) => AllServicesScreen(onOpenTab: widget.onOpenTab)),
    );
  }

  void _openWorker(Worker w) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkerScreen(worker: w, onOpenTab: widget.onOpenTab),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PastelBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Bottom space keeps content clear of the floating nav bar.
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
            children: [
              _Header(onOpenTab: widget.onOpenTab),
              const SizedBox(height: 18),
              _SearchBar(onTap: _openSearch),
              const SizedBox(height: 20),
              if (_banner != null)
                PromoBanner(data: _banner!, onBook: _openAllServices),
              const SizedBox(height: 26),
              SectionHeader(
                title: 'Services',
                actionLabel: 'See All',
                onAction: _openAllServices,
              ),
              const SizedBox(height: 14),
              if (_services == null && _servicesFailed)
                _Retry(onRetry: _load)
              else if (_services == null)
                const Center(child: CircularProgressIndicator())
              else
                _ServicesGrid(
                  services: _services!.where((s) => s.featured).toList(),
                  onService: (s) => openService(context, s, widget.onOpenTab),
                  onOthers: _openAllServices,
                ),
              const SizedBox(height: 26),
              const SectionHeader(title: 'Popular Near You'),
              const SizedBox(height: 14),
              if (_workers == null && _workersFailed)
                _Retry(onRetry: _load)
              else
                _WorkersSection(
                  workers: _workers,
                  onOpen: _openWorker,
                  onBook: (w) => w.available
                      ? bookWorker(context, w, widget.onOpenTab)
                      : _openWorker(w),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Greeting on the left, notification bell on the right. No avatar.
/// Logged out: just a welcome question, no name.
class _Header extends StatelessWidget {
  const _Header({required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ListenableBuilder(
            listenable: Listenable.merge(
                [AuthService.isLoggedIn, AuthService.userName]),
            builder: (context, _) {
              final loggedIn = AuthService.isLoggedIn.value;
              final name = loggedIn ? AuthService.userName.value : null;
              final headline = !loggedIn
                  ? 'What do you need today?'
                  : (name ?? 'Welcome back');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hello',
                    style: TextStyle(
                      color: HomeColors.navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    headline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: HomeColors.navy,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(width: 12),
        _BellButton(onOpenTab: onOpenTab),
      ],
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: NotificationCenter.unreadCount,
      builder: (context, count, _) {
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(18),
              elevation: 0,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => openNotifications(context, onOpenTab),
                child: const SizedBox(
                  width: 52,
                  height: 52,
                  child: Icon(Icons.notifications_rounded,
                      size: 26, color: HomeColors.navy),
                ),
              ),
            ),
            if (count > 0)
              Positioned(
                right: -4,
                top: -4,
                child: Container(
                  constraints:
                      const BoxConstraints(minWidth: 20, minHeight: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4565),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Looks like a search field; tapping opens the full search page.
class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Ink(
          height: 52,
          decoration: homeCardDecoration(radius: 26),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: const Row(
            children: [
              Icon(Icons.search_rounded, size: 24, color: HomeColors.navy),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Search workers, services, settings',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: HomeColors.muted, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServicesGrid extends StatelessWidget {
  const _ServicesGrid(
      {required this.services, required this.onService, required this.onOthers});

  final List<ServiceCategory> services;
  final ValueChanged<ServiceCategory> onService;
  final VoidCallback onOthers;

  @override
  Widget build(BuildContext context) {
    final items = [...services, Services.others];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 12,
        crossAxisSpacing: 10,
        childAspectRatio: 0.82,
      ),
      itemBuilder: (context, i) {
        final s = items[i];
        return ServiceTile(
          service: s,
          onTap: s == Services.others ? onOthers : () => onService(s),
        );
      },
    );
  }
}

class _WorkersSection extends StatelessWidget {
  const _WorkersSection({
    required this.workers,
    required this.onBook,
    required this.onOpen,
  });

  final List<Worker>? workers;
  final ValueChanged<Worker> onBook, onOpen;

  @override
  Widget build(BuildContext context) {
    final list = workers;
    if (list == null) {
      return Column(
        children: List.generate(
          3,
          (_) => Container(
            height: 110,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: homeCardDecoration(),
          ),
        ),
      );
    }
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No professionals found near you yet.',
            style: TextStyle(color: HomeColors.muted, fontSize: 15),
          ),
        ),
      );
    }
    return Column(
      children: [
        for (final w in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: WorkerCard(
              worker: w,
              onBook: () => onBook(w),
              onOpen: () => onOpen(w),
            ),
          ),
      ],
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text("Couldn't load. Tap to retry."),
        ),
      );
}
