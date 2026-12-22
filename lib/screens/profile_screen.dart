import 'package:flutter/material.dart';
import '../models/profile_models.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';
import '../theme/background_linear_gradient.dart';
import 'login_screen.dart';
import 'profile/user/user_profile_page.dart';
import 'profile/worker/worker_profile_page.dart';
import 'signup_screen.dart';

/// Profile page. If the user is not logged in it asks them to log in or
/// sign up; otherwise it shows the customer or worker profile.
/// Hosted inside [HomeScreen]'s Scaffold, so it has no Scaffold of its own.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AuthService.isLoggedIn,
      builder: (context, loggedIn, _) {
        if (loggedIn) {
          return const _LoggedInProfile();
        }
        return const PastelBackground(child: _LoginPrompt());
      },
    );
  }
}

class _LoggedInProfile extends StatefulWidget {
  const _LoggedInProfile();

  @override
  State<_LoggedInProfile> createState() => _LoggedInProfileState();
}

class _LoggedInProfileState extends State<_LoggedInProfile> {
  late Future<ProfileData> _future = ProfileService.profile();
  ProfileData? _last;

  Future<void> _reload() {
    final f = ProfileService.profile();
    setState(() => _future = f);
    return f.then<void>((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    return PastelBackground(
      child: SafeArea(
        bottom: false,
        child: FutureBuilder<ProfileData>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasData) _last = snap.data;
            final p = snap.data ?? _last;
            if (p == null) {
              if (!snap.hasError) {
                return const Center(child: CircularProgressIndicator());
              }
              return Center(
                child: TextButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text("Couldn't load profile. Tap to retry."),
                ),
              );
            }
            return p.isWorker
                ? WorkerProfilePage(profile: p, onChanged: _reload)
                : UserProfilePage(profile: p, onChanged: _reload);
          },
        ),
      ),
    );
  }
}

class _LoginPrompt extends StatelessWidget {
  const _LoginPrompt();

  static const _navy = Color(0xFF0B1230);
  static const _blue = Color(0xFF1677F2);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.account_circle_rounded, size: 72, color: _blue),
            const SizedBox(height: 16),
            const Text(
              'You are not logged in',
              style: TextStyle(
                color: _navy,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Log in or create an account to see your profile.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF1E2A5A),
                fontSize: 15,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _blue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LoginScreen(),
                  ),
                ),
                child: const Text(
                  'Log in',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _blue,
                  side: const BorderSide(color: _blue, width: 1.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SignupScreen(),
                  ),
                ),
                child: const Text(
                  'Sign up',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
