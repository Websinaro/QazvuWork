import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../components/auth_widgets.dart';
import '../../../models/worker_details.dart';

Future<Experience?> askExperience(BuildContext context, [Experience? initial]) =>
    showDialog<Experience>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ExperienceDialog(initial),
    );

class _ExperienceDialog extends StatefulWidget {
  const _ExperienceDialog(this.initial);

  final Experience? initial;

  @override
  State<_ExperienceDialog> createState() => _ExperienceDialogState();
}

class _ExperienceDialogState extends State<_ExperienceDialog> {
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _place = TextEditingController(text: widget.initial?.place);
  late final _from = TextEditingController(
      text: widget.initial?.fromYear.toString());
  late final _to =
      TextEditingController(text: widget.initial?.toYear?.toString());
  late final _description =
      TextEditingController(text: widget.initial?.description);
  late bool _current = widget.initial != null && widget.initial!.toYear == null;
  String? _error;

  @override
  void dispose() {
    for (final c in [_title, _place, _from, _to, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  void _done() {
    final year = DateTime.now().year;
    final from = int.tryParse(_from.text);
    final to = _current ? null : int.tryParse(_to.text);
    bool valid(int? y) => y != null && y >= 1950 && y <= year;

    final String? problem = _title.text.trim().isEmpty
        ? 'Enter your role, for example Electrician.'
        : !valid(from)
            ? 'Enter a start year between 1950 and $year.'
            : !_current && (!valid(to) || to! < from!)
                ? 'Enter an end year from $from to $year.'
                : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(Experience(
      title: _title.text.trim(),
      place: _place.text.trim(),
      fromYear: from!,
      toYear: to,
      description: _description.text.trim(),
    ));
  }

  Widget _field(TextEditingController c, String label,
          {int max = 60, int lines = 1}) =>
      TextField(
        controller: c,
        maxLength: max,
        maxLines: lines,
        decoration: InputDecoration(labelText: label, counterText: ''),
      );

  Widget _year(TextEditingController c, String label, {bool enabled = true}) =>
      TextField(
        controller: c,
        enabled: enabled,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        decoration: InputDecoration(labelText: label),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
            widget.initial == null ? 'Add experience' : 'Edit experience'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_title, 'Role'),
              _field(_place, 'Company or area (optional)', max: 80),
              Row(
                children: [
                  Expanded(child: _year(_from, 'From year')),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _year(_to, 'To year', enabled: !_current)),
                ],
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('I still work here'),
                value: _current,
                onChanged: (v) => setState(() => _current = v ?? false),
              ),
              _field(_description, 'What did you do? (optional)',
                  max: 300, lines: 3),
              if (_error != null)
                Text(_error!,
                    style: const TextStyle(color: AuthColors.error)),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          FilledButton(onPressed: _done, child: const Text('Done')),
        ],
      );
}
