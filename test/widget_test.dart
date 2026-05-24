import 'package:flutter_test/flutter_test.dart';
import 'package:chitty/main.dart';

void main() {
  testWidgets('App boots to groups screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ChitManagerApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Chitty'), findsOneWidget);
    expect(find.text('New Group'), findsOneWidget);
  });
}
