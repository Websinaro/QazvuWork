import 'package:flutter_test/flutter_test.dart';

import 'package:my_chat_app/main.dart';

void main() {
  testWidgets('Splash shows branding, then opens Home',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(milliseconds: 1600));

    expect(find.text('Your Building. Our Professionals.\nOne Platform.'),
        findsOneWidget);

    // Permission check fails in tests (no plugin) and is ignored; the splash
    // minimum time passes and Home opens.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Home'), findsOneWidget);
  });
}
