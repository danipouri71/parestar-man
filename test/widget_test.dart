import 'package:flutter_test/flutter_test.dart';
import 'package:parestar_man/main.dart';

void main() {
  testWidgets('ParestarManApp builds without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const ParestarManApp());
    expect(find.byType(ParestarManApp), findsOneWidget);
  });
}
