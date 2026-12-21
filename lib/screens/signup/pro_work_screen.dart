import 'package:flutter/material.dart';
import '../../components/auth_widgets.dart';
import 'pro_radius_screen.dart';
import 'signup_data.dart';
import '../../services/backend.dart';

/// Professional sign-up, step 2: choose the field(s) of work.
class ProWorkScreen extends StatefulWidget {
  const ProWorkScreen({super.key, required this.data});

  final ProSignupData data;

  @override
  State<ProWorkScreen> createState() => _ProWorkScreenState();
}

class _ProWorkScreenState extends State<ProWorkScreen> {
  final _custom = TextEditingController();
  late final Set<String> _selected = {...widget.data.categories};
  List<String> workCategories = [];
  List<String> _customItems = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final list = await Backend.services();
      if (!mounted) return;
      setState(() {
        workCategories = list.map((s) => s.name).toList();
        _customItems = _selected
            .where((c) => !workCategories.contains(c))
            .toList();
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = "Couldn't load the list. Add your work below.");
      }
    }
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _addCustom() {
    final text = _custom.text.trim();
    if (text.isEmpty) return;

    final exists = [...workCategories, ..._customItems]
        .any((c) => c.toLowerCase() == text.toLowerCase());
    setState(() {
      if (!exists) _customItems.add(text);
      // Select the matching item (existing or newly added).
      final match = [...workCategories, ..._customItems]
          .firstWhere((c) => c.toLowerCase() == text.toLowerCase());
      _selected.add(match);
      _error = null;
      _custom.clear();
    });
  }

  void _next() {
    if (_selected.isEmpty) {
      setState(() => _error = 'Choose at least one field of work');
      return;
    }
    widget.data.categories
      ..clear()
      ..addAll(_selected);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProRadiusScreen(data: widget.data),
      ),
    );
  }

  Widget _chip(String label, {bool removable = false}) {
    final selected = _selected.contains(label);
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AuthColors.blue,
      backgroundColor: Colors.white.withAlpha(200),
      side: BorderSide(
        color: selected ? AuthColors.blue : AuthColors.border,
        width: 1.2,
      ),
      labelStyle: TextStyle(
        color: selected ? Colors.white : AuthColors.navy,
        fontWeight: FontWeight.w600,
        fontSize: 14.5,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      onSelected: (v) => setState(() {
        v ? _selected.add(label) : _selected.remove(label);
        _error = null;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      title: 'Your Work',
      subtitle: 'What kind of work do you do?',
      step: 2,
      totalSteps: 4,
      children: [
        const SectionHeader(
          icon: Icons.handyman_rounded,
          title: 'Choose your field',
          subtitle: 'Select one or more',
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in workCategories) _chip(c),
              for (final c in _customItems) _chip(c),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeader(
          icon: Icons.add_circle_outline_rounded,
          title: 'Not listed?',
          subtitle: 'Add your own field of work',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _custom,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _addCustom(),
          style: const TextStyle(color: AuthColors.navy, fontSize: 17),
          decoration: pillDecoration(
            'e.g. Welding',
            suffix: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TextButton(
                onPressed: _addCustom,
                child: const Text(
                  'Add',
                  style: TextStyle(
                    color: AuthColors.blue,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        AuthErrorText(_error),
        GradientButton(label: 'Next', showChevron: true, onPressed: _next),
      ],
    );
  }
}
