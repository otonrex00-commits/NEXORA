import 'dart:ui' show Brightness, Size;
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart' show Colors, Image, MaterialApp, TextField, Scrollable, TextEditingController, Scaffold, Stack, Padding, EdgeInsets, InputDecoration, SizedBox, StackFit;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nexora/main.dart';
import 'package:nexora/home/arcade_screen.dart';
import 'package:nexora/auth/phone_auth_screen.dart';
import 'package:nexora/home/crypto_wallet_screen.dart';
import 'package:nexora/home/nexora_keyboard.dart';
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
  test('custom wallpaper persists and can be removed', () async {
    final controller = NexoraThemeController.instance;
    await controller.load();

    final wallpaper = Uint8List.fromList([12, 34, 56, 78]);
    await controller.setWallpaperBytes(wallpaper);
    expect(controller.hasWallpaper, isTrue);
    expect(controller.themeData.scaffoldBackgroundColor, Colors.transparent);

    await controller.load();
    expect(controller.wallpaperBytes, orderedEquals(wallpaper));

    await controller.clearWallpaper();
    expect(controller.hasWallpaper, isFalse);
    expect(controller.themeData.scaffoldBackgroundColor, isNot(Colors.transparent));
  });

  test('light theme uses a dark readable small-text color', () async {
    final controller = NexoraThemeController.instance;
    await controller.load();
    await controller.setLightMode(true);

    final smallTextColor = controller.themeData.textTheme.bodySmall?.color;
    expect(smallTextColor, isNotNull);
    expect(smallTextColor!.computeLuminance(), lessThan(0.5));

    await controller.setLightMode(false);
  });

  testWidgets('mobile sign-in opens the NEXORA keyboard and accepts input', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(const MaterialApp(
      home: Stack(
        fit: StackFit.expand,
        children: [
          PhoneAuthScreen(),
          NexoraKeyboardOverlay(),
        ],
      ),
    ));
    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();

    expect(find.byType(NexoraKeyboard), findsOneWidget);
    await tester.tap(find.text('q').last);
    await tester.pump();

    final identifierField = tester.widget<TextField>(find.byType(TextField).first);
    expect(identifierField.controller?.text, 'Q');
  });

  testWidgets('shared mobile keyboard handles all form fields and respects max length', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      NexoraKeyboardManager.hide();
    });
    final controller = TextEditingController();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: NexoraInputField(
                controller: controller,
                maxLength: 2,
                decoration: const InputDecoration(labelText: 'Test input'),
              ),
            ),
            const NexoraKeyboardOverlay(),
          ],
        ),
      ),
    ));

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.byType(NexoraKeyboard), findsOneWidget);

    await tester.tap(find.text('q').last);
    await tester.tap(find.text('w').last);
    await tester.tap(find.text('e').last);
    await tester.pump();

    expect(controller.text, 'Qw');
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('shared keyboard inserts line breaks in multiline fields', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      NexoraKeyboardManager.hide();
    });
    final controller = TextEditingController();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: NexoraInputField(
                controller: controller,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Message'),
              ),
            ),
            const NexoraKeyboardOverlay(),
          ],
        ),
      ),
    ));

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('↵'));
    await tester.pump();

    expect(controller.text, '\n');
    expect(NexoraKeyboardManager.active.value, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('desktop input keeps the native keyboard', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final controller = TextEditingController();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NexoraInputField(controller: controller),
      ),
    ));

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.readOnly, isFalse);
    await tester.enterText(find.byType(TextField), 'desktop input');
    expect(controller.text, 'desktop input');
    expect(find.byType(NexoraKeyboard), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('administrators use the same combined sign-in form', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PhoneAuthScreen()));

    expect(find.text('Administrator access'), findsNothing);
    expect(find.text('Sign in as administrator'), findsNothing);
    expect(find.text('Email or phone number'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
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


  testWidgets('arcade hub opens each playable game mode', (tester) async {
    await tester.view.setPhysicalSize(const Size(900, 1600));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: ArcadeScreen()));
    expect(find.text('NEXORA ARCADE'), findsOneWidget);
    expect(find.text('DUEL'), findsOneWidget);
    expect(find.text('NEXORA MATCH'), findsOneWidget);
    expect(find.text('BLAST'), findsOneWidget);
    expect(find.text('WORDS'), findsOneWidget);

    await tester.tap(find.text('NEXORA MATCH'));
    await tester.pumpAndSettle();
    expect(find.text('Level 1 · Match 3 or more tiles'), findsOneWidget);
    expect(find.text('MOVES LEFT'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to games'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BLAST'));
    await tester.pumpAndSettle();
    expect(find.text('Pop connected groups of 3 or more'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to games'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('WORDS'));
    await tester.pumpAndSettle();
    expect(find.text('UNSCRAMBLE THE WORD'), findsOneWidget);
    await tester.tap(find.text('REX'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Correct'), findsOneWidget);
  });

  testWidgets('Duel switches between computer and local two-player modes',
      (tester) async {
    await tester.view.setPhysicalSize(const Size(900, 1600));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: ArcadeScreen()));
    await tester.tap(find.text('DUEL'));
    await tester.pumpAndSettle();
    expect(find.text('Play computer'), findsOneWidget);
    expect(find.text('Two players'), findsOneWidget);
    expect(find.text('Your turn'), findsOneWidget);

    await tester.tap(find.text('Two players'));
    await tester.pumpAndSettle();
    expect(find.text('Player X'), findsOneWidget);
  });
}
