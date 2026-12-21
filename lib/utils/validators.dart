import 'package:flutter/widgets.dart';

class Validators {
  Validators._();

  static String? required(String? v, String message) =>
      (v == null || v.trim().isEmpty) ? message : null;

  static String? name(String? v) =>
      (v?.trim().length ?? 0) < 2 ? 'Enter your full name' : null;

  static String? email(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Enter your email';
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)
        ? null
        : 'Enter a valid email';
  }

  static String? phone(String? v) {
    final value = normalizePhone(v);
    return RegExp(r'^\+?\d{10,15}$').hasMatch(value)
        ? null
        : 'Enter a valid phone number';
  }

  static String normalizePhone(String? v) =>
      (v ?? '').replaceAll(RegExp(r'[\s-]'), '');

  static String? password(String? v) {
    if (v == null || v.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Include both letters and numbers';
    }
    return null;
  }

  static String? Function(String?) confirmPassword(
    TextEditingController original,
  ) =>
      (v) => v == original.text ? null : 'Passwords do not match';

  static String? pincode(String? v) =>
      RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '')
          ? null
          : 'Enter a valid 6-digit pincode';
}
