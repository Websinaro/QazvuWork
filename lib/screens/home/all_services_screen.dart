import 'package:flutter/material.dart';

import '../../models/service_category.dart';
import '../../theme/background_linear_gradient.dart';
import '../../components/auth_widgets.dart' show AuthBackButton;
import '../../services/backend.dart';
import 'home_ui.dart';
import 'service_tile.dart';

/// Every service the app offers ("See All" on the home page).
class AllServicesScreen extends StatelessWidget {
  const AllServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                    const SizedBox(width: 14),
                    const Text(
                      'All Services',
                      style: TextStyle(
                        color: HomeColors.navy,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<ServiceCategory>>(
                  future: Backend.services(),
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return const Center(
                          child: Text("Couldn't load services. Go back and retry."));
                    }
                    final all = snap.data;
                    if (all == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  itemCount: all.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.95,
                  ),
                  itemBuilder: (context, i) {
                    final s = all[i];
                    return ServiceTile(
                      service: s,
                      onTap: () {
                        if (!requireLogin(context)) return;
                        showComingSoon(context, 'Booking ${s.name}');
                      },
                    );
                  },
                );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
