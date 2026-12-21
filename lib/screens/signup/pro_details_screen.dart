import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../components/auth_widgets.dart';
import '../../utils/validators.dart';
import 'pro_work_screen.dart';
import 'signup_data.dart';

/// Professional sign-up, step 1: photo, name, contact, password, address.
class ProDetailsScreen extends StatefulWidget {
  const ProDetailsScreen({super.key});

  @override
  State<ProDetailsScreen> createState() => _ProDetailsScreenState();
}

class _ProDetailsScreenState extends State<ProDetailsScreen> {
  final _data = ProSignupData();
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _address1 = TextEditingController();
  final _address2 = TextEditingController();
  final _pincode = TextEditingController();

  bool _photoError = false;

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _email,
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

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (picked != null && mounted) {
        setState(() {
          _data.photo = picked;
          _photoError = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the camera or gallery')),
      );
    }
  }

  void _next() {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    setState(() => _photoError = _data.photo == null);
    if (!valid || _data.photo == null) return;

    _data
      ..name = _name.text.trim()
      ..phone = Validators.normalizePhone(_phone.text)
      ..email = _email.text.trim()
      ..password = _password.text
      ..address1 = _address1.text.trim()
      ..address2 = _address2.text.trim()
      ..pincode = _pincode.text.trim();

    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProWorkScreen(data: _data)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      title: 'Your Details',
      subtitle: 'Tell us about yourself',
      step: 1,
      totalSteps: 4,
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PhotoPicker(
                  photo: _data.photo,
                  hasError: _photoError,
                  onTap: _pickPhoto,
                ),
                const SizedBox(height: 22),
                GlassCard(
                  child: Column(
                    children: [
                      CardTextField(
                        controller: _name,
                        hint: 'Full Name',
                        icon: Icons.person_outline_rounded,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        validator: Validators.name,
                      ),
                      const CardDivider(),
                      CardTextField(
                        controller: _phone,
                        hint: 'Phone Number',
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        validator: Validators.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9+\s-]')),
                        ],
                      ),
                      const CardDivider(),
                      CardTextField(
                        controller: _email,
                        hint: 'Email Address',
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        validator: Validators.email,
                      ),
                      const CardDivider(),
                      PasswordCardField(
                        controller: _password,
                        hint: 'Password',
                        validator: Validators.password,
                      ),
                      const CardDivider(),
                      PasswordCardField(
                        controller: _confirm,
                        hint: 'Confirm Password',
                        validator: Validators.confirmPassword(_password),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                const SectionHeader(
                  icon: Icons.home_rounded,
                  title: 'Address',
                  subtitle: 'Where are you based?',
                ),
                const SizedBox(height: 12),
                PillTextField(
                  controller: _address1,
                  hint: 'Address Line 1',
                  validator: (v) =>
                      Validators.required(v, 'Enter your address'),
                ),
                const SizedBox(height: 12),
                PillTextField(
                  controller: _address2,
                  hint: 'Address Line 2 (Optional)',
                ),
                const SizedBox(height: 12),
                PillTextField(
                  controller: _pincode,
                  hint: 'Pincode',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  validator: Validators.pincode,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                ),
                const SizedBox(height: 28),
                GradientButton(
                  label: 'Next',
                  showChevron: true,
                  onPressed: _next,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({
    required this.photo,
    required this.hasError,
    required this.onTap,
  });

  final XFile? photo;
  final bool hasError;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withAlpha(200),
                  border: Border.all(
                    color: hasError ? AuthColors.error : Colors.white,
                    width: 3,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x261677F2),
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
                  image: photo == null
                      ? null
                      : DecorationImage(
                          image: FileImage(File(photo!.path)),
                          fit: BoxFit.cover,
                        ),
                ),
                child: photo == null
                    ? const Icon(Icons.person_rounded,
                        size: 56, color: AuthColors.iconBlue)
                    : null,
              ),
              Positioned(
                right: 0,
                bottom: 2,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AuthColors.blue,
                  ),
                  child: const Icon(Icons.photo_camera_rounded,
                      size: 19, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          hasError ? 'Please add your photo' : 'Add your photo',
          style: TextStyle(
            color: hasError ? AuthColors.error : AuthColors.muted,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
