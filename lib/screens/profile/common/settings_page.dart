import 'package:flutter/material.dart';
import 'package:my_chat_app/components/auth_widgets.dart';
import 'package:my_chat_app/models/profile_models.dart';
import 'package:my_chat_app/services/auth_service.dart';
import 'package:my_chat_app/services/profile_service.dart';
import '../profile_ui.dart';
import 'history_pages.dart';

/// Shared by customers and workers: change email / phone / password, log out.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.onChanged});
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Settings',
        children: [
          LoadView<ProfileData>(
            load: ProfileService.profile,
            builder: (context, p, reload) {
              Future<void> done(String msg) async {
                toast(context, msg);
                await reload();
                await onChanged();
              }

              void open(Widget page) => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => page));

              return Column(children: [
                MenuTile(
                  icon: Icons.bookmark_border_rounded,
                  title: 'Saved workers',
                  onTap: () => open(const SavedWorkersPage()),
                ),
                MenuTile(
                  icon: Icons.history_rounded,
                  title: 'Booking history',
                  onTap: () => open(const BookingHistoryPage()),
                ),
                MenuTile(
                  icon: Icons.forum_outlined,
                  title: 'Message history',
                  onTap: () => open(const MessageHistoryPage()),
                ),
                MenuTile(
                  icon: Icons.call_outlined,
                  title: 'Call history',
                  onTap: () => open(const CallHistoryPage()),
                ),
                MenuTile(
                  icon: Icons.email_outlined,
                  title: 'Change email',
                  subtitle: p.email,
                  onTap: () async {
                    final ok = await showFormDialog(context,
                        title: 'Change email',
                        fields: const [
                          FieldSpec('New email', keyboard: TextInputType.emailAddress, validator: validEmail),
                          FieldSpec('Current password', obscure: true),
                        ],
                        onSubmit: (v) => ProfileService.changeEmail(v[0], v[1]));
                    if (ok && context.mounted) await done('Email updated');
                  },
                ),
                MenuTile(
                  icon: Icons.phone_outlined,
                  title: 'Change phone number',
                  subtitle: p.phone,
                  onTap: () async {
                    final ok = await showFormDialog(context,
                        title: 'Change phone number',
                        fields: const [
                          FieldSpec('New phone number', keyboard: TextInputType.phone, validator: validPhone),
                          FieldSpec('Current password', obscure: true),
                        ],
                        onSubmit: (v) => ProfileService.changePhone(v[0], v[1]));
                    if (ok && context.mounted) await done('Phone number updated');
                  },
                ),
                MenuTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'Change password',
                  onTap: () async {
                    final ok = await showFormDialog(context,
                        title: 'Change password',
                        fields: [
                          const FieldSpec('Current password', obscure: true),
                          FieldSpec('New password (min 8 characters)',
                              obscure: true,
                              validator: (v) => v.length < 8 ? 'Use at least 8 characters.' : null),
                        ],
                        onSubmit: (v) => ProfileService.changePassword(v[0], v[1]));
                    if (ok && context.mounted) await done('Password updated');
                  },
                ),
                MenuTile(
                  icon: Icons.logout_rounded,
                  title: 'Log out',
                  onTap: () async {
                    if (!await confirmDialog(context, 'Log out of your account?', yes: 'Log out')) return;
                    if (!context.mounted) return;
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    await AuthService.logout();
                  },
                ),
              ]);
            },
          ),
        ],
      );
}
