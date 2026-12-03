import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (url.isNotEmpty && key.isNotEmpty) {
    await Supabase.initialize(url: url, publishableKey: key);
    runApp(const NexoraApp());
  } else {
    runApp(const NexoraApp(configurationMissing: true));
  }
}

class NexoraApp extends StatelessWidget {
  const NexoraApp({super.key, this.configurationMissing = false});
  final bool configurationMissing;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'NEXORA', debugShowCheckedModeBanner: false,
    // ignore: deprecated_member_use
    builder: (context, child) => MaterialUiCompatibilityBridge(child: child!),
    theme: ThemeData(useMaterial3: true, brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF10131B),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6578F6),
        brightness: Brightness.dark)),
    home: configurationMissing ? const _ConfigurationScreen() : const NexoraAuthGate(),
  );
}

class _ConfigurationScreen extends StatelessWidget {
  const _ConfigurationScreen();
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: Padding(padding: EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('NEXORA', style: TextStyle(fontSize: 26,
          fontWeight: FontWeight.w800, letterSpacing: 3)),
        SizedBox(height: 16),
        Text('Configuration is missing. Supply SUPABASE_URL and '
          'SUPABASE_PUBLISHABLE_KEY as dart-define values.',
          textAlign: TextAlign.center),
      ]))),
  );
}
