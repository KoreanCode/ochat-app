import 'package:flutter_test/flutter_test.dart';
import 'package:ochat_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows server setup for a first launch', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const OchatApp());
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('서버 연결'), findsOneWidget);
    expect(find.text('연결 후 시작'), findsOneWidget);
  });
}
