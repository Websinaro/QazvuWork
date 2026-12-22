import 'package:flutter/material.dart';
import 'package:my_chat_app/components/auth_widgets.dart';
import 'package:my_chat_app/screens/home/home_ui.dart';
import 'package:my_chat_app/services/profile_service.dart';
import '../profile_ui.dart';
import 'tickets_page.dart';

class SupportPage extends StatelessWidget {
  const SupportPage({super.key});

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Contact support',
        subtitle: 'We are here to help.',
        children: [
          LoadView<Map<String, dynamic>>(
            load: ProfileService.support,
            builder: (context, s, _) {
              Widget row(IconData i, String label, String? v) => v == null
                  ? const SizedBox.shrink()
                  : ProfileCard(
                      onTap: () => copyText(context, v),
                      child: Row(children: [
                        Icon(i, color: HomeColors.blue),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(label, style: const TextStyle(color: HomeColors.muted, fontSize: 13)),
                            Text(v, style: const TextStyle(color: HomeColors.navy, fontSize: 16, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                        const Icon(Icons.copy_rounded, size: 20, color: HomeColors.muted),
                      ]),
                    );
              return Column(children: [
                row(Icons.phone_rounded, 'Phone (tap to copy)', s['phone'] as String?),
                row(Icons.email_rounded, 'Email (tap to copy)', s['email'] as String?),
                row(Icons.schedule_rounded, 'Hours', s['hours'] as String?),
                const SizedBox(height: 12),
                GradientButton(
                  label: 'Raise a ticket',
                  onPressed: () async {
                    if (await newTicketDialog(context) && context.mounted) {
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TicketsPage()));
                    }
                  },
                ),
              ]);
            },
          ),
        ],
      );
}
