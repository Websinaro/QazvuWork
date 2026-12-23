import 'package:flutter/material.dart';
import 'package:my_chat_app/components/auth_widgets.dart';
import 'package:my_chat_app/models/profile_models.dart';
import 'package:my_chat_app/screens/home/home_ui.dart';
import 'package:my_chat_app/services/profile_service.dart';
import '../../booking/job_flow.dart';
import '../profile_ui.dart';

class JobsPage extends StatelessWidget {
  const JobsPage({super.key});

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'My jobs',
        children: [
          LoadView<List<Order>>(
            load: ProfileService.orders,
            builder: (context, all, reload) {
              final jobs = all.where((o) => o.asWorker).toList();
              Future<void> set(Order o, String status) async {
                if (await guarded(context, () => ProfileService.setOrderStatus(o.id, status))) await reload();
              }

              if (jobs.isEmpty) return const EmptyState(Icons.work_outline_rounded, 'No jobs yet');
              return Column(children: [
                for (final o in jobs)
                  ProfileCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Text(o.service,
                              style: const TextStyle(color: HomeColors.navy, fontSize: 17, fontWeight: FontWeight.w800)),
                        ),
                        StatusChip(o.status),
                      ]),
                      const SizedBox(height: 6),
                      Text(fmtDate(o.scheduledAt), style: const TextStyle(color: HomeColors.muted)),
                      if (o.person != null) Text('Customer: ${o.person}', style: const TextStyle(color: HomeColors.muted)),
                      if (o.address.isNotEmpty) Text(o.address, style: const TextStyle(color: HomeColors.muted)),
                      if (o.price != null)
                        Text('₹${o.price}', style: const TextStyle(color: HomeColors.navy, fontWeight: FontWeight.w700)),
                      if (o.status == 'pending')
                        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                          TextButton(
                              onPressed: () => set(o, 'declined'),
                              child: const Text('Decline', style: TextStyle(color: AuthColors.error))),
                          FilledButton(onPressed: () async {
                              if (await guarded(context, () => acceptJob(context, o.id))) await reload();
                            }, child: const Text('Accept')),
                        ]),
                      if (o.status == 'accepted')
                        const Text('Finish this job from the Booking tab.',
                            style: TextStyle(color: HomeColors.muted)),
                    ]),
                  ),
              ]);
            },
          ),
        ],
      );
}
