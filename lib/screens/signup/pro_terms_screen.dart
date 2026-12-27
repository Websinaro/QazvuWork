import 'dart:convert';

import 'package:flutter/material.dart';
import '../../components/auth_widgets.dart';
import '../../services/backend.dart';
import '../../services/auth_service.dart';
import '../../theme/background_linear_gradient.dart';
import '../profile/worker/worker_details_screen.dart';
import 'signup_data.dart';

/// Professional sign-up, step 4: read the rules and terms to the bottom,
/// then accept and send the sign-up to the backend.
class ProTermsScreen extends StatefulWidget {
  const ProTermsScreen({super.key, required this.data});

  final ProSignupData data;

  @override
  State<ProTermsScreen> createState() => _ProTermsScreenState();
}

class _ProTermsScreenState extends State<ProTermsScreen> {
  final _scroll = ScrollController();
  bool _readToEnd = false;
  bool _loading = false;
  String? _error;
  ({String version, String text})? _terms;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_checkEnd);
    // If the text is short enough to fit, there is nothing to scroll.
    _loadTerms();
  }

  Future<void> _loadTerms() async {
    setState(() => _error = null);
    try {
      final terms = await Backend.terms('professional');
      if (!mounted) return;
      setState(() => _terms = terms);
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkEnd());
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load the terms.");
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _checkEnd() {
    if (_terms == null || _readToEnd || !_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.maxScrollExtent <= 0 || pos.pixels >= pos.maxScrollExtent - 24) {
      setState(() => _readToEnd = true);
    }
  }

  Future<void> _accept() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final d = widget.data;
    final center = d.center;

    // Sent as multipart/form-data because it includes the profile photo.
    // Nested values are JSON strings.
    final error = await AuthService.signupMultipart(
      {
        'role': 'professional',
        'name': d.name,
        'email': d.email,
        'phone': d.phone,
        'password': d.password,
        'address1': d.address1,
        'address2': d.address2,
        'pincode': d.pincode,
        'categories': jsonEncode(d.categories.toList()),
        if (center != null)
          'serviceArea': jsonEncode({
            'lat': center.latitude,
            'lng': center.longitude,
            'radiusKm': d.radiusKm.round(),
          }),
        'acceptedTerms': 'true',
        'termsVersion': _terms!.version,
      },
      filePath: d.photo?.path,
    );

    if (!mounted) return;
    if (error == null) {
      final navigator = Navigator.of(context);
      if (AuthService.isLoggedIn.value) {
        navigator.pushAndRemoveUntil(
          MaterialPageRoute<void>(
              builder: (_) => const WorkerDetailsScreen(onboarding: true)),
          (route) => route.isFirst,
        );
      } else {
        navigator.popUntil((route) => route.isFirst);
      }
    } else {
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PastelBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: AuthBackButton(),
                ),
                const SizedBox(height: 12),
                const AuthTitle(
                  title: 'Rules & Terms',
                  subtitle: 'Please read before you join',
                ),
                const SizedBox(height: 14),
                const StepBar(step: 4, total: 4),
                const SizedBox(height: 16),
                Expanded(
                  child: GlassCard(
                    child: Scrollbar(
                      controller: _scroll,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _scroll,
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          _terms?.text.trim() ?? 'Loading…',
                          style: const TextStyle(
                            color: Color(0xFF1E2A5A),
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (!_readToEnd)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.keyboard_double_arrow_down_rounded,
                            size: 18, color: AuthColors.muted),
                        SizedBox(width: 6),
                        Text(
                          'Scroll to the bottom to continue',
                          style: TextStyle(
                              color: AuthColors.muted, fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                AuthErrorText(_error),
                if (_terms == null && _error != null)
                  TextButton(onPressed: _loadTerms, child: const Text('Retry')),
                GradientButton(
                  label: 'Accept & Sign Up',
                  loading: _loading,
                  onPressed: _readToEnd ? _accept : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
