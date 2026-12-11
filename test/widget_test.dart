import 'package:flutter_test/flutter_test.dart';
import 'package:alarm_system_app/main.dart';

void main() {
  testWidgets('application starts and shows its title', (tester) async {
    await tester.pumpWidget(const AlarmApp());
    await tester.pump();
    expect(find.text('Alarme ESP32'), findsOneWidget);
  });
}
