import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/main.dart';

void main() {
  testWidgets('shows setup instructions when backend configuration is absent',
      (tester) async {
    await tester.pumpWidget(const NexoraApp(configurationMissing: true));
    expect(find.text('NEXORA'), findsOneWidget);
    expect(find.textContaining('Configuration is missing'), findsOneWidget);
  });
}
