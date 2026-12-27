import 'package:flutter/material.dart';
import 'config/config.dart';
import 'screens/splash_screen.dart';
import 'services/call_service.dart';
import 'services/push_service.dart';
import 'services/realtime_service.dart';
import 'services/tracking_service.dart';
import 'services/tune_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  RealtimeService.init(); // connects whenever the user is logged in
  CallService.init(); // shows incoming calls on any page
  TuneService.sync(); // fetch call tones in the background
  TrackingService.init();
  PushService.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appName,
      navigatorKey: CallService.navigatorKey,
      scaffoldMessengerKey: CallService.messengerKey,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const SplashScreen(),
    );
  }
}
