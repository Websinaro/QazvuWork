import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../components/auth_widgets.dart';
import '../../components/terms_sheet.dart';
import '../../services/backend.dart';
import '../../services/auth_service.dart';
import '../../services/location_service.dart';
import '../../utils/validators.dart';

/// Sign-up for people who want to book services.
class CustomerSignupScreen extends StatefulWidget {
  const CustomerSignupScreen({super.key});

  @override
  State<CustomerSignupScreen> createState() => _CustomerSignupScreenState();
}

class _CustomerSignupScreenState extends State<CustomerSignupScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _address1 = TextEditingController();
  final _address2 = TextEditingController();
  final _pincode = TextEditingController();

  LocationResult? _location;
  bool _detecting = false;
  bool _askedToEnable = false;

  bool _agreed = false;
  bool _showTermsError = false;
  ({String version, String text})? _terms;

  /// Loads the current terms once; they must be available to sign up.
  Future<({String version, String text})?> _loadTerms() async {
    try {
      return _terms ??= await Backend.terms('customer');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Couldn't load the terms. Please try again.")));
      }
      return null;
    }
  }
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _detectLocation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final c in [
      _name,
      _email,
      _phone,
      _password,
      _confirm,
      _address1,
      _address2,
      _pincode,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Re-check when the user comes back from the system settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final status = _location?.status;
    if (state == AppLifecycleState.resumed &&
        (status == LocationStatus.serviceOff ||
            status == LocationStatus.deniedForever)) {
      _detectLocation();
    }
  }

  Future<void> _detectLocation({bool userInitiated = false}) async {
    if (_detecting) return;
    setState(() => _detecting = true);

    final result = await LocationService.detect();
    if (!mounted) return;
    setState(() {
      _detecting = false;
      _location = result;
    });

    switch (result.status) {
      case LocationStatus.ok:
        if (_pincode.text.isEmpty && result.postalCode != null) {
          _pincode.text = result.postalCode!;
        }
      case LocationStatus.serviceOff:
        if (userInitiated || !_askedToEnable) {
          _askedToEnable = true;
          await _askToTurnOnLocation();
        }
      case LocationStatus.deniedForever:
        if (userInitiated) await LocationService.openAppSettings();
      case LocationStatus.denied:
      case LocationStatus.error:
        break;
    }
  }

  Future<void> _askToTurnOnLocation() async {
    final turnOn = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Turn on location'),
        content: const Text(
          'Please turn on your device location so we can find services '
          'near you.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Turn on'),
          ),
        ],
      ),
    );
    if (turnOn == true) await LocationService.openLocationSettings();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    setState(() => _showTermsError = !_agreed);
    if (!valid || !_agreed) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    final loc = _location;
    final terms = await _loadTerms();
    if (!mounted) return;
    if (terms == null) {
      setState(() => _loading = false);
      return;
    }

    final error = await AuthService.signup({
      'role': 'customer',
      'name': _name.text.trim(),
      'email': _email.text.trim(),
      'phone': Validators.normalizePhone(_phone.text),
      'password': _password.text,
      'address': {
        'line1': _address1.text.trim(),
        'line2': _address2.text.trim(),
        'pincode': _pincode.text.trim(),
      },
      if (loc != null && loc.ok)
        'location': {
          'lat': loc.latitude,
          'lng': loc.longitude,
          'label': loc.label,
        },
      'acceptedTerms': true,
      'termsVersion': terms.version,
    });

    if (!mounted) return;
    if (error == null) {
      // Back to the main screen (Profile reacts to the login state).
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      title: 'Create Account',
      subtitle: 'Join QazvuWork and get started',
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassCard(
                  child: Column(
                    children: [
                      CardTextField(
                        controller: _name,
                        hint: 'Full Name',
                        icon: Icons.person_outline_rounded,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        enabled: !_loading,
                        validator: Validators.name,
                      ),
                      const CardDivider(),
                      CardTextField(
                        controller: _email,
                        hint: 'Email Address',
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        enabled: !_loading,
                        validator: Validators.email,
                      ),
                      const CardDivider(),
                      CardTextField(
                        controller: _phone,
                        hint: 'Phone Number',
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        enabled: !_loading,
                        validator: Validators.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9+\s-]')),
                        ],
                      ),
                      const CardDivider(),
                      PasswordCardField(
                        controller: _password,
                        hint: 'Password',
                        enabled: !_loading,
                        validator: Validators.password,
                      ),
                      const CardDivider(),
                      PasswordCardField(
                        controller: _confirm,
                        hint: 'Confirm Password',
                        enabled: !_loading,
                        textInputAction: TextInputAction.next,
                        validator: Validators.confirmPassword(_password),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                const SectionHeader(
                  icon: Icons.location_on_rounded,
                  title: 'Your Location',
                  subtitle: 'Find services near you',
                ),
                const SizedBox(height: 12),
                _LocationField(
                  result: _location,
                  detecting: _detecting,
                  onTap: () => _detectLocation(userInitiated: true),
                ),
                const SizedBox(height: 26),
                const SectionHeader(
                  icon: Icons.home_rounded,
                  title: 'Address',
                  subtitle: 'Enter your address',
                ),
                const SizedBox(height: 12),
                PillTextField(
                  controller: _address1,
                  hint: 'Address Line 1',
                  enabled: !_loading,
                  validator: (v) =>
                      Validators.required(v, 'Enter your address'),
                ),
                const SizedBox(height: 12),
                PillTextField(
                  controller: _address2,
                  hint: 'Address Line 2 (Optional)',
                  enabled: !_loading,
                ),
                const SizedBox(height: 22),
                const SectionHeader(
                  icon: Icons.pin_drop_rounded,
                  title: 'Pincode',
                ),
                const SizedBox(height: 12),
                PillTextField(
                  controller: _pincode,
                  hint: 'Enter Pincode',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  enabled: !_loading,
                  validator: Validators.pincode,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                ),
                const SizedBox(height: 20),
                _TermsRow(
                  loadTerms: _loadTerms,
                  agreed: _agreed,
                  showError: _showTermsError,
                  onChanged: _loading
                      ? null
                      : (v) => setState(() {
                            _agreed = v;
                            _showTermsError = false;
                          }),
                ),
                const SizedBox(height: 16),
                AuthErrorText(_error),
                GradientButton(
                  label: 'Sign Up',
                  loading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Shows the detected location (or why it is not available) and lets the
/// user tap to retry / open settings.
class _LocationField extends StatelessWidget {
  const _LocationField({
    required this.result,
    required this.detecting,
    required this.onTap,
  });

  final LocationResult? result;
  final bool detecting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    var text = 'Select Location';
    var isProblem = false;

    if (detecting) {
      text = 'Detecting your location…';
    } else if (result != null) {
      switch (result!.status) {
        case LocationStatus.ok:
          text = result!.label ??
              '${result!.latitude!.toStringAsFixed(5)}, '
                  '${result!.longitude!.toStringAsFixed(5)}';
        case LocationStatus.serviceOff:
          text = 'Location is off. Tap to turn it on';
          isProblem = true;
        case LocationStatus.denied:
          text = 'Location permission needed. Tap to allow';
          isProblem = true;
        case LocationStatus.deniedForever:
          text = 'Permission blocked. Tap to open settings';
          isProblem = true;
        case LocationStatus.error:
          text = 'Could not get location. Tap to retry';
          isProblem = true;
      }
    }

    return Material(
      color: Colors.white.withAlpha(190),
      shape: StadiumBorder(
        side: BorderSide(
          color: isProblem ? AuthColors.error : AuthColors.border,
          width: 1.2,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: detecting ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isProblem ? AuthColors.error : AuthColors.navy,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              detecting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Icon(
                      (result?.ok ?? false)
                          ? Icons.check_circle_rounded
                          : Icons.my_location_rounded,
                      color: (result?.ok ?? false)
                          ? const Color(0xFF1E9E5A)
                          : AuthColors.blue,
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TermsRow extends StatelessWidget {
  const _TermsRow({
    required this.loadTerms,
    required this.agreed,
    required this.showError,
    required this.onChanged,
  });

  final Future<({String version, String text})?> Function() loadTerms;
  final bool agreed;
  final bool showError;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: Checkbox(
                value: agreed,
                activeColor: AuthColors.blue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                onChanged:
                    onChanged == null ? null : (v) => onChanged!(v ?? false),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'I agree to the ',
              style: TextStyle(color: AuthColors.navy, fontSize: 15.5),
            ),
            GestureDetector(
              onTap: () async {
                final terms = await loadTerms();
                if (terms == null || !context.mounted) return;
                showTermsSheet(
                  context,
                  title: 'Terms and Conditions',
                  text: terms.text,
                );
              },
              child: const Text(
                'Terms and Conditions',
                style: TextStyle(
                  color: AuthColors.blue,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (showError)
          const Padding(
            padding: EdgeInsets.only(left: 40, top: 4),
            child: Text(
              'Please accept the Terms and Conditions',
              style: TextStyle(color: AuthColors.error, fontSize: 12.5),
            ),
          ),
      ],
    );
  }
}
