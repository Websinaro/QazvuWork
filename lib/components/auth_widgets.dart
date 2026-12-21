import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/background_linear_gradient.dart';
import 'logo_slot.dart';

class AuthColors {
  AuthColors._();

  static const navy = Color(0xFF0B1230);
  static const blue = Color(0xFF0A5BE0);
  static const iconBlue = Color(0xFF1B5FC4);
  static const muted = Color(0xFF4A5F8A);
  static const error = Color(0xFFD13438);
  static const border = Color(0xFFDDE7FA);
}

class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withAlpha(190),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.of(context).maybePop(),
        child: const SizedBox(
          width: 46,
          height: 46,
          child: Icon(Icons.chevron_left_rounded,
              size: 30, color: AuthColors.navy),
        ),
      ),
    );
  }
}

/// Common page for the sign-up screens: gradient background, back button,
/// a space reserved for the logo, centred title / subtitle and an optional
/// step progress bar.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.step,
    this.totalSteps,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final int? step;
  final int? totalSteps;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PastelBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthHeader(),
                const SizedBox(height: 4),
                AuthTitle(title: title, subtitle: subtitle),
                if (step != null && totalSteps != null) ...[
                  const SizedBox(height: 16),
                  StepBar(step: step!, total: totalSteps!),
                ],
                const SizedBox(height: 24),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Back button on the left, space for the logo in the middle.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 110,
      child: Stack(
        children: [
          Align(alignment: Alignment.topLeft, child: AuthBackButton()),
          Center(child: LogoSlot(height: 110)),
        ],
      ),
    );
  }
}

class AuthTitle extends StatelessWidget {
  const AuthTitle({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AuthColors.navy,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AuthColors.muted, fontSize: 17),
          ),
        ],
      ],
    );
  }
}

class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'Step $step of $total',
          style: const TextStyle(
            color: AuthColors.muted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: step / total,
            minHeight: 6,
            backgroundColor: const Color(0xFFD6E3FA),
            valueColor: const AlwaysStoppedAnimation(Color(0xFF4DA3FF)),
          ),
        ),
      ],
    );
  }
}

class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(170),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withAlpha(230), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x141677F2),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// A text row with a leading icon, used inside a [GlassCard].
class CardTextField extends StatelessWidget {
  const CardTextField({
    super.key,
    required this.controller,
    required this.hint,
    required this.icon,
    this.validator,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.autofillHints,
    this.obscure = false,
    this.suffix,
    this.enabled = true,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscure;
  final Widget? suffix;
  final bool enabled;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      obscureText: obscure,
      enabled: enabled,
      validator: validator,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      onFieldSubmitted: onSubmitted,
      style: const TextStyle(color: AuthColors.navy, fontSize: 17),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AuthColors.muted, fontSize: 17),
        prefixIcon: Padding(
          padding: const EdgeInsetsDirectional.only(start: 20, end: 16),
          child: Icon(icon, color: AuthColors.iconBlue, size: 24),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        suffixIcon: suffix,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        contentPadding:
            const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        errorStyle: const TextStyle(color: AuthColors.error, fontSize: 12.5),
      ),
    );
  }
}

class CardDivider extends StatelessWidget {
  const CardDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(left: 60, right: 20),
      child: Divider(height: 1, thickness: 1, color: Color(0xFFD3E3F5)),
    );
  }
}

/// Password row with a show / hide eye.
class PasswordCardField extends StatefulWidget {
  const PasswordCardField({
    super.key,
    required this.controller,
    required this.hint,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.autofillHints = const [AutofillHints.newPassword],
    this.enabled = true,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final String? Function(String?)? validator;
  final TextInputAction textInputAction;
  final Iterable<String> autofillHints;
  final bool enabled;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordCardField> createState() => _PasswordCardFieldState();
}

class _PasswordCardFieldState extends State<PasswordCardField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return CardTextField(
      controller: widget.controller,
      hint: widget.hint,
      icon: Icons.lock_outline_rounded,
      obscure: _obscure,
      validator: widget.validator,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      enabled: widget.enabled,
      onSubmitted: widget.onSubmitted,
      suffix: IconButton(
        icon: Icon(
          _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          color: AuthColors.muted,
        ),
        onPressed: () => setState(() => _obscure = !_obscure),
      ),
    );
  }
}

InputDecoration pillDecoration(String hint, {Widget? suffix}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide(color: color, width: 1.2),
      );

  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: AuthColors.muted, fontSize: 17),
    suffixIcon: suffix,
    filled: true,
    fillColor: Colors.white.withAlpha(190),
    contentPadding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
    enabledBorder: border(AuthColors.border),
    disabledBorder: border(AuthColors.border),
    focusedBorder: border(AuthColors.blue),
    errorBorder: border(AuthColors.error),
    focusedErrorBorder: border(AuthColors.error),
  );
}

class PillTextField extends StatelessWidget {
  const PillTextField({
    super.key,
    required this.controller,
    required this.hint,
    this.validator,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.sentences,
    this.enabled = true,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final bool enabled;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      enabled: enabled,
      onFieldSubmitted: onSubmitted,
      style: const TextStyle(color: AuthColors.navy, fontSize: 17),
      decoration: pillDecoration(hint),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2, left: 6, right: 14),
          child: Icon(icon, color: AuthColors.navy, size: 28),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AuthColors.navy,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style:
                      const TextStyle(color: AuthColors.muted, fontSize: 15),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class AuthErrorText extends StatelessWidget {
  const AuthErrorText(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        message!,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: AuthColors.error,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.showChevron = false,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final bool loading;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Opacity(
      opacity: (onPressed == null && !loading) ? 0.5 : 1,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: const LinearGradient(
            colors: [Color(0xFF4DA3FF), Color(0xFF7C8CE0), Color(0xFFF79AB8)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x334DA3FF),
              blurRadius: 20,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (showChevron) ...[
                          const SizedBox(width: 8),
                          const Icon(Icons.chevron_right_rounded,
                              color: Colors.white, size: 26),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
