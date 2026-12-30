import 'package:flutter/material.dart';

import '../../components/auth_widgets.dart';
import '../../models/service_category.dart';
import '../../models/worker.dart';
import '../../services/backend.dart';
import '../profile/profile_ui.dart';
import 'worker_card.dart';
import 'worker_screen.dart';

/// Workers who do one service. Tap a card for details, or book directly.
class ServiceWorkersScreen extends StatelessWidget {
  const ServiceWorkersScreen(this.service,
      {super.key, required this.onOpenTab});

  final ServiceCategory service;
  final ValueChanged<int> onOpenTab;

  Future<List<Worker>> _load() async {
    final wanted = service.name.trim().toLowerCase();
    return (await Backend.nearbyWorkers())
        .where((w) => w.trade.trim().toLowerCase() == wanted)
        .toList();
  }

  void _open(BuildContext context, Worker w, ValueChanged<int> leave) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => WorkerScreen(worker: w, onOpenTab: leave)));

  /// Closes every page above the tabs, then switches tab.
  ValueChanged<int> _leave(BuildContext context) {
    final navigator = Navigator.of(context); // still valid after popping
    return (tab) {
      navigator.popUntil((r) => r.isFirst);
      onOpenTab(tab);
    };
  }

  @override
  Widget build(BuildContext context) {
    final leave = _leave(context);
    return AuthPage(
        title: service.name,
        children: [
          LoadView<List<Worker>>(
            load: _load,
            builder: (context, workers, reload) => workers.isEmpty
                ? EmptyState(Icons.person_search_rounded,
                    'No ${service.name} workers yet')
                : Column(children: [
                    for (final w in workers)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: WorkerCard(
                          worker: w,
                          onOpen: () => _open(context, w, leave),
                          onBook: () => w.available
                              ? bookWorker(context, w, leave)
                              : _open(context, w, leave),
                        ),
                      ),
                  ]),
          ),
        ],
      );
  }
}

void openService(BuildContext context, ServiceCategory service,
        ValueChanged<int> onOpenTab) =>
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ServiceWorkersScreen(service, onOpenTab: onOpenTab)));
