import 'package:flutter/material.dart';
import 'package:my_chat_app/components/auth_widgets.dart';
import 'package:my_chat_app/models/profile_models.dart';
import 'package:my_chat_app/screens/home/home_ui.dart';
import 'package:my_chat_app/services/profile_service.dart';
import '../profile_ui.dart';

class AddressesPage extends StatelessWidget {
  const AddressesPage({super.key});

  Future<bool> _edit(BuildContext context, Address? a) => showFormDialog(context,
      title: a == null ? 'Add address' : 'Edit address',
      fields: [
        FieldSpec('Label (Home, Work…)', initial: a?.label ?? ''),
        FieldSpec('Address', initial: a?.line1 ?? '', maxLines: 2),
        FieldSpec('City', initial: a?.city ?? ''),
        FieldSpec('Pincode',
            initial: a?.pincode ?? '',
            keyboard: TextInputType.number,
            validator: (v) => RegExp(r'^\d{6}$').hasMatch(v) ? null : 'Enter a 6-digit pincode.'),
      ],
      onSubmit: (v) => ProfileService.saveAddress(
          a?.id, {'label': v[0], 'line1': v[1], 'city': v[2], 'pincode': v[3]}));

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Saved addresses',
        children: [
          LoadView<List<Address>>(
            load: ProfileService.addresses,
            builder: (context, list, reload) => Column(children: [
              GradientButton(
                label: 'Add address',
                onPressed: () async {
                  if (await _edit(context, null)) await reload();
                },
              ),
              const SizedBox(height: 16),
              if (list.isEmpty) const EmptyState(Icons.location_off_outlined, 'No saved addresses'),
              for (final a in list)
                ProfileCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(a.label,
                          style: const TextStyle(color: HomeColors.navy, fontSize: 17, fontWeight: FontWeight.w800)),
                      if (a.isDefault) ...[const SizedBox(width: 8), const StatusChip('completed')],
                    ]),
                    const SizedBox(height: 4),
                    Text('${a.line1}\n${a.city} - ${a.pincode}', style: const TextStyle(color: HomeColors.muted, height: 1.4)),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (!a.isDefault)
                        TextButton(
                          onPressed: () async {
                            final ok = await guarded(context, () => ProfileService.saveAddress(a.id, {
                                  'label': a.label, 'line1': a.line1, 'city': a.city, 'pincode': a.pincode, 'isDefault': true}));
                            if (ok) await reload();
                          },
                          child: const Text('Make default'),
                        ),
                      IconButton(
                        icon: const Icon(Icons.edit_rounded, color: HomeColors.blue),
                        onPressed: () async {
                          if (await _edit(context, a)) await reload();
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: AuthColors.error),
                        onPressed: () async {
                          if (!await confirmDialog(context, 'Delete this address?')) return;
                          if (!context.mounted) return;
                          if (await guarded(context, () => ProfileService.deleteAddress(a.id))) await reload();
                        },
                      ),
                    ]),
                  ]),
                ),
            ]),
          ),
        ],
      );
}
