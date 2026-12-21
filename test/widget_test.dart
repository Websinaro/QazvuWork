import 'package:flutter_test/flutter_test.dart';

import 'package:my_chat_app/main.dart';

void main() {
  testWidgets('Splash screen shows app name and tagline',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(milliseconds: 1600));

    expect(find.text('QazvuWork'), findsOneWidget);
    expect(
      find.text('Your Building. Our Professionals. One Platform.'),
      findsOneWidget,
    );
  });
}
