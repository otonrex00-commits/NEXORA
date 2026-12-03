import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/main.dart';

void main() {
  testWidgets('shows the fixed NEXORA brand launch screen first',
      (tester) async {
    await tester.pumpWidget(const NexoraApp(configurationMissing: true));
    expect(find.byType(NexoraLaunchScreen), findsOneWidget);
    expect(find.text('NEXORA'), findsOneWidget);
    expect(find.textContaining('Configuration is missing'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();
    expect(find.textContaining('Configuration is missing'), findsOneWidget);
  });
}
