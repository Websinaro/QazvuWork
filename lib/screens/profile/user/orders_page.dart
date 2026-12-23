import 'package:flutter/material.dart';
import 'package:my_chat_app/components/auth_widgets.dart';
import 'package:my_chat_app/models/profile_models.dart';
import 'package:my_chat_app/screens/home/home_ui.dart';
import 'package:my_chat_app/services/profile_service.dart';
import '../profile_ui.dart';

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'My orders',
        children: [
          LoadView<List<Order>>(
            load: () async =>
                (await ProfileService.orders()).where((o) => !o.asWorker).toList(),
            builder: (context, orders, reload) => orders.isEmpty
                ? const EmptyState(Icons.receipt_long_rounded, 'No orders yet')
                : Column(children: [
                    for (final o in orders)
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
                          if (o.person != null) Text('Worker: ${o.person}', style: const TextStyle(color: HomeColors.muted)),
                          if (o.address.isNotEmpty) Text(o.address, style: const TextStyle(color: HomeColors.muted)),
                          if (o.price != null)
                            Text('₹${o.price}', style: const TextStyle(color: HomeColors.navy, fontWeight: FontWeight.w700)),
                          if (o.status == 'pending' || o.status == 'accepted')
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () async {
                                  if (!await confirmDialog(context, 'Cancel this order?')) return;
                                  if (!context.mounted) return;
                                  if (await guarded(context, () => ProfileService.cancelOrder(o.id))) await reload();
                                },
                                child: const Text('Cancel order', style: TextStyle(color: AuthColors.error)),
                              ),
                            ),
                        ]),
                      ),
                  ]),
          ),
        ],
      );
}
