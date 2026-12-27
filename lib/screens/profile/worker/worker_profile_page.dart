import 'package:flutter/material.dart';
import 'package:my_chat_app/models/profile_models.dart';
import 'package:my_chat_app/screens/home/home_ui.dart';
import 'package:my_chat_app/services/profile_service.dart';
import '../common/settings_page.dart';
import '../common/support_page.dart';
import '../common/tickets_page.dart';
import '../profile_ui.dart';
import 'jobs_page.dart';
import 'my_reviews_page.dart';
import 'worker_details_screen.dart';

/// Worker profile: availability, stats, jobs, tickets, support, settings.
class WorkerProfilePage extends StatefulWidget {
  const WorkerProfilePage({super.key, required this.profile, required this.onChanged});
  final ProfileData profile;
  final Future<void> Function() onChanged;

  @override
  State<WorkerProfilePage> createState() => _WorkerProfilePageState();
}

class _WorkerProfilePageState extends State<WorkerProfilePage> {
  late bool _available = widget.profile.available;

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _toggle(bool v) async {
    setState(() => _available = v);
    final ok = await guarded(context, () => ProfileService.update({'available': v}));
    if (!ok && mounted) setState(() => _available = !v);
  }

  Widget _stat(String value, String label) => Expanded(
        child: Column(children: [
          Text(value, style: const TextStyle(color: HomeColors.navy, fontSize: 20, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(color: HomeColors.muted, fontSize: 12.5)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return RefreshIndicator(
      onRefresh: widget.onChanged,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 130),
        children: [
          ProfileHeader(
            name: p.name,
            lines: [if (p.trade != null) p.trade!, p.email, p.phone],
            onEdit: () async {
              final ok = await showFormDialog(context,
                  title: 'Edit name',
                  fields: [FieldSpec('Full name', initial: p.name)],
                  onSubmit: (v) => ProfileService.update({'name': v[0]}));
              if (ok) await widget.onChanged();
            },
          ),
          ProfileCard(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Available for work',
                      style: TextStyle(color: HomeColors.navy, fontSize: 16.5, fontWeight: FontWeight.w700)),
                  Text(_available ? 'Customers can book you' : 'You are hidden from bookings',
                      style: const TextStyle(color: HomeColors.muted, fontSize: 13.5)),
                ]),
              ),
              Switch(value: _available, onChanged: _toggle),
            ]),
          ),
          ProfileCard(
            child: Row(children: [
              _stat(p.rating == 0 ? '-' : p.rating.toStringAsFixed(1), 'Rating'),
              _stat('${p.jobsDone}', 'Jobs done'),
              _stat(p.serviceRadiusKm == null ? '-' : '${p.serviceRadiusKm} km', 'Service area'),
            ]),
          ),
          MenuTile(
              icon: Icons.badge_outlined,
              title: 'Work details',
              subtitle: 'Experience, work photos, about',
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WorkerDetailsScreen()));
                await widget.onChanged();
              }),
          MenuTile(icon: Icons.star_outline_rounded, title: 'My reviews', onTap: () => _open(const MyReviewsPage())),
          MenuTile(icon: Icons.work_outline_rounded, title: 'My jobs', onTap: () => _open(const JobsPage())),
          MenuTile(icon: Icons.confirmation_number_outlined, title: 'Support tickets', onTap: () => _open(const TicketsPage())),
          MenuTile(icon: Icons.support_agent_rounded, title: 'Contact support', onTap: () => _open(const SupportPage())),
          MenuTile(icon: Icons.settings_rounded, title: 'Settings', subtitle: 'Email, phone, password', onTap: () => _open(SettingsPage(onChanged: widget.onChanged))),
        ],
      ),
    );
  }
}
