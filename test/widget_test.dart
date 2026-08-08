
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_attendance/main.dart';

void main() {
  testWidgets('App loads smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartAttendanceApp());
    expect(find.text('Smart Attendance'), findsOneWidget);
  });
}