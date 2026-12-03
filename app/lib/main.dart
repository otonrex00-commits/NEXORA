import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  runApp(NexoraApp(
    configurationMissing: url.isEmpty || key.isEmpty,
    backendUrl: url,
    publishableKey: key,
  ));
}

class NexoraApp extends StatefulWidget {
  const NexoraApp({
    super.key,
    this.configurationMissing = false,
    this.backendUrl = '',
    this.publishableKey = '',
  });

  final bool configurationMissing;
  final String backendUrl;
  final String publishableKey;

  @override
  State<NexoraApp> createState() => _NexoraAppState();
}

class _NexoraAppState extends State<NexoraApp> {
  bool _launching = true;
  bool _backendReady = false;
  Timer? _launchTimer;

  @override
  void initState() {
    super.initState();
    _initialiseBackend();
    _launchTimer = Timer(const Duration(milliseconds: 1550), () {
      if (mounted) setState(() => _launching = false);
    });
  }

  Future<void> _initialiseBackend() async {
    if (widget.configurationMissing) return;
    try {
      await Supabase.initialize(
        url: widget.backendUrl,
        publishableKey: widget.publishableKey,
      );
      if (mounted) setState(() => _backendReady = true);
    } catch (_) {
      // Keep the app on a safe configuration state rather than exposing
      // backend details or continuing with a partially initialised client.
      if (mounted) setState(() => _backendReady = false);
    }
  }

  @override
  void dispose() {
    _launchTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appReady = widget.configurationMissing || _backendReady;
    return MaterialApp(
      title: 'NEXORA',
      debugShowCheckedModeBanner: false,
      // ignore: deprecated_member_use
      builder: (context, child) =>
          MaterialUiCompatibilityBridge(child: child!),
      theme: _brandTheme,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: _launching
            ? const NexoraLaunchScreen(key: ValueKey('brand-launch'))
            : !appReady
                ? const _ConfigurationScreen(key: ValueKey('configuration'))
                : widget.configurationMissing
                    ? const _ConfigurationScreen(key: ValueKey('configuration'))
                    : const NexoraAuthGate(key: ValueKey('application')),
      ),
    );
  }
}

/// Brand-owned launch styling. Do not read Theme.of(context), user settings,
/// device brightness, subscription state, or theme-store selections here.
class NexoraLaunchScreen extends StatelessWidget {
  const NexoraLaunchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF0B1020),
      body: Center(
        child: _NexoraLaunchWordmark(),
      ),
    );
  }
}

class _NexoraLaunchWordmark extends StatefulWidget {
  const _NexoraLaunchWordmark();

  @override
  State<_NexoraLaunchWordmark> createState() => _NexoraLaunchWordmarkState();
}

class _NexoraLaunchWordmarkState extends State<_NexoraLaunchWordmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  )..forward();

  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.08, 0.78, curve: Curves.easeOut),
  );

  late final Animation<double> _scale = Tween<double>(
    begin: 0.965,
    end: 1,
  ).animate(CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  ));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: ScaleTransition(
        scale: _scale,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'NEXORA',
              style: TextStyle(
                color: Color(0xFFF5F7FC),
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: 5.2,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: 34,
              height: 2,
              decoration: BoxDecoration(
                color: const Color(0xFF8293FF),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final ThemeData _brandTheme = ThemeData(
  useMaterial3: true,
  brightness: Brightness.dark,
  scaffoldBackgroundColor: const Color(0xFF10131B),
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF6578F6),
    brightness: Brightness.dark,
  ),
);

class _ConfigurationScreen extends StatelessWidget {
  const _ConfigurationScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'NEXORA',
                  style: TextStyle(fontSize: 26,
                      fontWeight: FontWeight.w800, letterSpacing: 3),
                ),
                SizedBox(height: 16),
                Text(
                  'Configuration is missing. Supply SUPABASE_URL and '
                  'SUPABASE_PUBLISHABLE_KEY as dart-define values.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
}
