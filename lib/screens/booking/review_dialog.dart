import 'package:flutter/material.dart';

import '../../components/auth_widgets.dart';
import '../../models/profile_models.dart';
import '../../services/profile_service.dart';
import '../profile/profile_ui.dart' show errorText;

Future<bool> askReview(BuildContext context, Order order) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ReviewDialog(order),
  );
  return ok == true;
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog(this.order);

  final Order order;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _comment = TextEditingController();
  int _rating = 0;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ProfileService.review(
          widget.order.id, _rating, _comment.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Rate ${widget.order.person ?? 'the worker'}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      tooltip: '$i stars',
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                      onPressed:
                          _sending ? null : () => setState(() => _rating = i),
                      icon: Icon(
                        i <= _rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: const Color(0xFFF5B400),
                        size: 34,
                      ),
                    ),
                ],
              ),
              TextField(
                controller: _comment,
                enabled: !_sending,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'How was the work? (optional)'),
              ),
              if (_error != null)
                Text(_error!,
                    style: const TextStyle(color: AuthColors.error)),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed:
                  _sending ? null : () => Navigator.of(context).pop(false),
              child: const Text('Later')),
          FilledButton(
              onPressed: _rating == 0 || _sending ? null : _send,
              child: Text(_sending ? 'Sending…' : 'Submit')),
        ],
      );
}
