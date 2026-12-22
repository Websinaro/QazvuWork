import 'package:flutter/material.dart';
import 'package:my_chat_app/models/profile_models.dart';
import 'package:my_chat_app/services/profile_service.dart';
import '../common/settings_page.dart';
import '../common/support_page.dart';
import '../common/tickets_page.dart';
import '../profile_ui.dart';
import 'addresses_page.dart';
import 'orders_page.dart';

/// Customer profile: details, addresses, orders, tickets, support, settings.
class UserProfilePage extends StatelessWidget {
  const UserProfilePage({super.key, required this.profile, required this.onChanged});
  final ProfileData profile;
  final Future<void> Function() onChanged;

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: onChanged,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 130),
          children: [
            ProfileHeader(
              name: profile.name,
              lines: [profile.email, profile.phone],
              onEdit: () async {
                final ok = await showFormDialog(context,
                    title: 'Edit name',
                    fields: [FieldSpec('Full name', initial: profile.name)],
                    onSubmit: (v) => ProfileService.update({'name': v[0]}));
                if (ok) await onChanged();
              },
            ),
            MenuTile(icon: Icons.receipt_long_rounded, title: 'My orders', onTap: () => _open(context, const OrdersPage())),
            MenuTile(icon: Icons.location_on_outlined, title: 'Saved addresses', onTap: () => _open(context, const AddressesPage())),
            MenuTile(icon: Icons.confirmation_number_outlined, title: 'Support tickets', onTap: () => _open(context, const TicketsPage())),
            MenuTile(icon: Icons.support_agent_rounded, title: 'Contact support', onTap: () => _open(context, const SupportPage())),
            MenuTile(icon: Icons.settings_rounded, title: 'Settings', subtitle: 'Email, phone, password', onTap: () => _open(context, SettingsPage(onChanged: onChanged))),
          ],
        ),
      );
}
