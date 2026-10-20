import 'package:flutter_test/flutter_test.dart';

import 'package:kafila_run/main.dart';

void main() {
  testWidgets('app boots with start overlay', (WidgetTester tester) async {
    await tester.pumpWidget(const KafilaApp());
    await tester.pump();
    expect(find.text('START'), findsOneWidget);
  });
}
