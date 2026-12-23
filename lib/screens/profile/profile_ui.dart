import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:my_chat_app/components/auth_widgets.dart';
import 'package:my_chat_app/screens/home/home_ui.dart';
import 'package:my_chat_app/services/backend.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String fmtDate(DateTime? d) {
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]} ${d.year}, $h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
}

String errorText(Object e) =>
    e is ApiError ? e.message : 'Network problem. Please try again.';

void toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(message), behavior: SnackBarBehavior.floating));

Future<bool> confirmDialog(BuildContext context, String text,
    {String yes = 'Yes'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
      ],
    ),
  );
  return r == true;
}

/// Runs [action]; shows the server's error as a toast. Returns true on success.
Future<bool> guarded(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } catch (e) {
    if (context.mounted) toast(context, errorText(e));
    return false;
  }
}

class FieldSpec {
  const FieldSpec(this.label,
      {this.initial = '',
      this.keyboard,
      this.obscure = false,
      this.maxLines = 1,
      this.validator});
  final String label, initial;
  final TextInputType? keyboard;
  final bool obscure;
  final int maxLines;
  final String? Function(String)? validator;
}

/// Small form in a dialog. [onSubmit] may throw; the message is shown inside
/// the dialog. Returns true when saved.
Future<bool> showFormDialog(
  BuildContext context, {
  required String title,
  required List<FieldSpec> fields,
  required Future<void> Function(List<String> values) onSubmit,
  String submitLabel = 'Save',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _FormDialog(
        title: title, fields: fields, onSubmit: onSubmit, submitLabel: submitLabel),
  );
  return ok == true;
}

class _FormDialog extends StatefulWidget {
  const _FormDialog(
      {required this.title,
      required this.fields,
      required this.onSubmit,
      required this.submitLabel});
  final String title, submitLabel;
  final List<FieldSpec> fields;
  final Future<void> Function(List<String>) onSubmit;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  late final _ctrls = [
    for (final f in widget.fields) TextEditingController(text: f.initial)
  ];
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final values = <String>[];
    for (var i = 0; i < _ctrls.length; i++) {
      final f = widget.fields[i];
      final v = f.obscure ? _ctrls[i].text : _ctrls[i].text.trim();
      if (v.isEmpty) return setState(() => _error = 'Please fill in all fields.');
      final bad = f.validator?.call(v);
      if (bad != null) return setState(() => _error = bad);
      values.add(v);
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(values);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < _ctrls.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: _ctrls[i],
                  enabled: !_busy,
                  obscureText: widget.fields[i].obscure,
                  keyboardType: widget.fields[i].keyboard,
                  maxLines: widget.fields[i].obscure ? 1 : widget.fields[i].maxLines,
                  decoration: InputDecoration(labelText: widget.fields[i].label),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!,
                    style: const TextStyle(color: AuthColors.error, fontSize: 13.5)),
              ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(widget.submitLabel)),
        ],
      );
}

/// Loads data, shows a spinner / retry, and hands [reload] to the builder.
class LoadView<T> extends StatefulWidget {
  const LoadView({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() reload) builder;

  @override
  State<LoadView<T>> createState() => _LoadViewState<T>();
}

class _LoadViewState<T> extends State<LoadView<T>> {
  T? _data;
  bool _has = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    if (mounted && !_has) setState(() => _failed = false);
    try {
      final d = await widget.load();
      if (mounted) {
        setState(() {
          _data = d;
          _has = true;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted && !_has) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_has) return widget.builder(context, _data as T, _run);
    if (_failed) {
      return Center(
        child: TextButton.icon(
          onPressed: _run,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text("Couldn't load. Tap to retry."),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.all(32),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class ProfileCard extends StatelessWidget {
  const ProfileCard({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          decoration: homeCardDecoration(),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: onTap,
              child: Padding(padding: const EdgeInsets.all(16), child: child),
            ),
          ),
        ),
      );
}

class MenuTile extends StatelessWidget {
  const MenuTile(
      {super.key, required this.icon, required this.title, this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ProfileCard(
        onTap: onTap,
        child: Row(children: [
          Icon(icon, color: HomeColors.blue, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      color: HomeColors.navy, fontSize: 16.5, fontWeight: FontWeight.w700)),
              if (subtitle != null)
                Text(subtitle!,
                    style: const TextStyle(color: HomeColors.muted, fontSize: 13.5)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: HomeColors.muted),
        ]),
      );
}

class ProfileHeader extends StatelessWidget {
  const ProfileHeader(
      {super.key, required this.name, required this.lines, required this.onEdit});
  final String name;
  final List<String> lines;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => ProfileCard(
        child: Row(children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: HomeColors.blue,
            child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                style: const TextStyle(
                    color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  style: const TextStyle(
                      color: HomeColors.navy, fontSize: 20, fontWeight: FontWeight.w800)),
              for (final l in lines)
                Text(l, style: const TextStyle(color: HomeColors.muted, fontSize: 14)),
            ]),
          ),
          IconButton(
              onPressed: onEdit,
              tooltip: 'Edit name',
              icon: const Icon(Icons.edit_rounded, color: HomeColors.blue)),
        ]),
      );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final c = switch (status) {
      'completed' || 'closed' => HomeColors.green,
      'cancelled' || 'declined' => AuthColors.error,
      'accepted' => HomeColors.blue,
      _ => const Color(0xFFE08A00),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Text(
          switch (status) {
            'declined' => 'Rejected',
            'on_the_way' => 'On the way',
            'more_days' => 'More days',
            'otp' => 'Confirm code',
            'billing' => 'Billing',
            _ => status[0].toUpperCase() + status.substring(1),
          },
          style: TextStyle(color: c, fontSize: 12.5, fontWeight: FontWeight.w700)),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(children: [
          Icon(icon, size: 56, color: HomeColors.muted),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(color: HomeColors.muted, fontSize: 15)),
        ]),
      );
}

Future<void> copyText(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) toast(context, 'Copied');
}

String? validEmail(String v) =>
    RegExp(r'^\S+@\S+\.\S+$').hasMatch(v) ? null : 'Enter a valid email.';
String? validPhone(String v) =>
    RegExp(r'^\+?\d{10,13}$').hasMatch(v) ? null : 'Enter a valid phone number.';
