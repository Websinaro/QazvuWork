import 'package:flutter/material.dart';
import 'package:my_chat_app/components/auth_widgets.dart';
import 'package:my_chat_app/models/profile_models.dart';
import 'package:my_chat_app/screens/home/home_ui.dart';
import 'package:my_chat_app/services/profile_service.dart';
import '../profile_ui.dart';

Future<bool> newTicketDialog(BuildContext context) => showFormDialog(context,
    title: 'New ticket',
    submitLabel: 'Submit',
    fields: const [
      FieldSpec('Subject'),
      FieldSpec('Describe the problem', maxLines: 4, keyboard: TextInputType.multiline),
    ],
    onSubmit: (v) => ProfileService.createTicket(v[0], v[1]));

class TicketsPage extends StatelessWidget {
  const TicketsPage({super.key});

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Support tickets',
        children: [
          LoadView<List<Ticket>>(
            load: ProfileService.tickets,
            builder: (context, tickets, reload) => Column(children: [
              GradientButton(
                label: 'New ticket',
                onPressed: () async {
                  if (await newTicketDialog(context)) await reload();
                },
              ),
              const SizedBox(height: 16),
              if (tickets.isEmpty) const EmptyState(Icons.confirmation_number_outlined, 'No tickets yet'),
              for (final t in tickets)
                ProfileCard(
                  onTap: () async {
                    await Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => TicketPage(id: t.id)));
                    await reload();
                  },
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t.subject,
                            style: const TextStyle(color: HomeColors.navy, fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(fmtDate(t.createdAt), style: const TextStyle(color: HomeColors.muted, fontSize: 13)),
                      ]),
                    ),
                    StatusChip(t.open ? 'open' : 'closed'),
                  ]),
                ),
            ]),
          ),
        ],
      );
}

class TicketPage extends StatelessWidget {
  const TicketPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Ticket',
        children: [
          LoadView<Ticket>(
            load: () => ProfileService.ticket(id),
            builder: (context, t, reload) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t.subject,
                  style: const TextStyle(color: HomeColors.navy, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              for (final m in t.messages)
                Align(
                  alignment: m.fromSupport ? Alignment.centerLeft : Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
                    decoration: BoxDecoration(
                      color: m.fromSupport ? Colors.white : HomeColors.blue,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.text, style: TextStyle(color: m.fromSupport ? HomeColors.navy : Colors.white, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(fmtDate(m.at),
                          style: TextStyle(fontSize: 11, color: m.fromSupport ? HomeColors.muted : Colors.white70)),
                    ]),
                  ),
                ),
              if (t.open)
                _ReplyBox(onSend: (text) async {
                  if (await guarded(context, () => ProfileService.reply(id, text))) await reload();
                })
              else
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('This ticket is closed.', textAlign: TextAlign.center, style: TextStyle(color: HomeColors.muted)),
                ),
            ]),
          ),
        ],
      );
}

class _ReplyBox extends StatefulWidget {
  const _ReplyBox({required this.onSend});
  final Future<void> Function(String) onSend;

  @override
  State<_ReplyBox> createState() => _ReplyBoxState();
}

class _ReplyBoxState extends State<_ReplyBox> {
  final _c = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _c.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    await widget.onSend(text);
    if (!mounted) return;
    _c.clear();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: TextField(
            controller: _c,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'Write a reply', filled: true, fillColor: Colors.white),
          ),
        ),
        IconButton(
          onPressed: _busy ? null : _send,
          icon: const Icon(Icons.send_rounded, color: HomeColors.blue),
        ),
      ]);
}
