import 'package:financet_app/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('FinanceTApp builds cleanly inside ProviderScope', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: FinanceTApp(),
      ),
    );
    await tester.pump();
    expect(find.byType(FinanceTApp), findsOneWidget);
  });
}
