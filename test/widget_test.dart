import 'package:flutter_test/flutter_test.dart';
import 'package:tag_config/main.dart';

void main() {
  testWidgets('App renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const TagConfigApp());
    expect(find.text('Tag Config'), findsOneWidget);
  });
}
