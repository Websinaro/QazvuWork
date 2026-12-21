import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../login_screen.dart';

/// Colours and small helpers shared by the home page widgets.
class HomeColors {
  HomeColors._();

  static const navy = Color(0xFF0B1230);
  static const blue = Color(0xFF1677F2);
  static const muted = Color(0xFF5A6B8F);
  static const green = Color(0xFF1FA463);
}

BoxDecoration homeCardDecoration({double radius = 22}) => BoxDecoration(
      color: Colors.white.withValues(alpha: 0.78),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Colors.white.withValues(alpha: 0.95)),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF0B63F6).withValues(alpha: 0.08),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    );

/// Placeholder for screens that are not built yet.
void showComingSoon(BuildContext context, String what) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('$what is coming soon'),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 110),
      ),
    );
}

/// Booking needs an account. Returns true when the user is logged in,
/// otherwise opens the login page and returns false.
bool requireLogin(BuildContext context) {
  if (AuthService.isLoggedIn.value) return true;
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
  );
  return false;
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(
            color: HomeColors.blue,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: HomeColors.navy,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (actionLabel != null)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                children: [
                  Text(
                    actionLabel!,
                    style: const TextStyle(
                      color: HomeColors.blue,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: HomeColors.blue, size: 22),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
