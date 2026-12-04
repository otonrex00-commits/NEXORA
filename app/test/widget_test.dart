import 'dart:ui' show Brightness;
import 'package:material_ui/material_ui.dart' show Image, MaterialApp, TextField, Scrollable;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nexora/main.dart';
import 'package:nexora/auth/phone_auth_screen.dart';
import 'package:nexora/home/crypto_wallet_screen.dart';
import 'package:nexora/theme/nexora_theme_controller.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows the supplied NEXORA brand mark before app entry',
      (tester) async {
    await tester.pumpWidget(const NexoraApp(configurationMissing: true));
    expect(find.byType(NexoraLaunchScreen), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.textContaining('could not connect'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pumpAndSettle();
    expect(find.textContaining('could not connect'), findsOneWidget);
  });

  test('paid themes remain locked until server entitlement is connected', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = NexoraThemeController.instance;
    await controller.load();

    expect(await controller.select(NexoraThemeKind.go), isFalse);
    expect(await controller.select(NexoraThemeKind.premium), isFalse);
    expect(await controller.select(NexoraThemeKind.diamond), isFalse);
    expect(await controller.select(NexoraThemeKind.gold), isFalse);
    expect(await controller.select(NexoraThemeKind.obsidian), isFalse);
    expect(await controller.select(NexoraThemeKind.aurora), isFalse);
    expect(controller.selected, NexoraThemeKind.defaultTheme);

    expect(await controller.select(NexoraThemeKind.myTheme), isTrue);
    expect(controller.selected, NexoraThemeKind.myTheme);
  });

  test('light and dark appearance preference persists across reloads', () async {
    final controller = NexoraThemeController.instance;
    await controller.load();

    expect(controller.isLight, isFalse);
    expect(controller.themeData.brightness, Brightness.dark);

    await controller.setLightMode(true);
    expect(controller.isLight, isTrue);
    expect(controller.themeData.brightness, Brightness.light);

    await controller.load();
    expect(controller.isLight, isTrue);
    expect(controller.themeData.brightness, Brightness.light);

    await controller.setLightMode(false);
    expect(controller.isLight, isFalse);
    expect(controller.themeData.brightness, Brightness.dark);
  });
  testWidgets('administrator access opens the dedicated Autonre login', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PhoneAuthScreen()));

    await tester.tap(find.text('Administrator access'));
    await tester.pumpAndSettle();

    expect(find.text('Administrator access'), findsOneWidget);
    expect(find.text('Sign in as administrator'), findsOneWidget);
    final usernameField = tester.widget<TextField>(find.byType(TextField).first);
    expect(usernameField.controller?.text, 'Autonre');
  });

  testWidgets('crypto wallet clearly exposes testnets and keeps transfers inactive',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CryptoWalletScreen()));

    expect(find.text('TESTNET ONLY'), findsOneWidget);
    expect(find.text('Base Sepolia'), findsOneWidget);
    expect(find.text('Ethereum Sepolia'), findsOneWidget);
    for (final network in [
      'Polygon Amoy',
      'BNB Smart Chain Testnet',
      'Solana Devnet',
      'TRON Nile',
      'Bitcoin Signet',
    ]) {
      await tester.dragUntilVisible(
        find.text(network), find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text(network), findsOneWidget);
    }
    await tester.dragUntilVisible(
      find.textContaining('Do not send real cryptocurrency'),
      find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.textContaining('Do not send real cryptocurrency'), findsOneWidget);
    expect(find.text('Send'), findsNothing);
    expect(find.text('Receive'), findsNothing);
  });

}
