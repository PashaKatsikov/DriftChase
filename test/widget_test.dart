import 'package:flutter_test/flutter_test.dart';

import 'package:drift_chase/main.dart';

void main() {
  testWidgets('App boots to loading screen', (WidgetTester tester) async {
    await tester.pumpWidget(const DriftChaseApp());
    expect(find.byType(DriftChaseApp), findsOneWidget);
  });
}
