import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth/auth_gate.dart';
import 'theme/nexora_theme_controller.dart';
import 'home/nexora_keyboard.dart';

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
  bool _backendFailed = false;
  Timer? _launchTimer;

  @override
  void initState() {
    super.initState();
    NexoraThemeController.instance.load();
    _initialiseBackend();
    _launchTimer = Timer(const Duration(milliseconds: 1850), () {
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
      if (mounted) {
        setState(() {
          _backendReady = true;
          _backendFailed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _backendReady = false;
          _backendFailed = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _launchTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showLaunch = _launching ||
        (!widget.configurationMissing && !_backendReady && !_backendFailed);
    return AnimatedBuilder(
      animation: NexoraThemeController.instance,
      builder: (context, _) => MaterialApp(
        title: 'NEXORA',
        debugShowCheckedModeBanner: false,
        theme: NexoraThemeController.instance.themeData,
        builder: (context, child) {
        final wallpaper = NexoraThemeController.instance.wallpaperBytes;
        final light = NexoraThemeController.instance.isLightAppearance;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: wallpaper == null
                ? Colors.transparent
                : (light ? const Color(0xFFF4F2EE) : Colors.black),
            image: wallpaper == null
                ? null
                : DecorationImage(
                    image: MemoryImage(wallpaper),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      light
                          ? Colors.white.withValues(alpha: 0.78)
                          : Colors.black.withValues(alpha: 0.56),
                      BlendMode.srcOver,
                    ),
                  ),
          ),
          child: ValueListenableBuilder<NexoraKeyboardTarget?>(
            valueListenable: NexoraKeyboardManager.active,
            builder: (context, keyboardTarget, _) {
              final media = MediaQuery.of(context);
              final insets = media.viewInsets;
              final adjustedInsets = keyboardTarget == null
                  ? insets
                  : EdgeInsets.fromLTRB(
                      insets.left,
                      insets.top,
                      insets.right,
                      NexoraKeyboardManager.keyboardHeight,
                    );
              return Stack(
                fit: StackFit.expand,
                children: [
                  MediaQuery(
                    data: media.copyWith(viewInsets: adjustedInsets),
                    child: child ?? const SizedBox.shrink(),
                  ),
                  if (!showLaunch)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: const Color(0xFFC9A96E),
                              width: 1.25,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const NexoraKeyboardOverlay(),
                ],
              );
            },
          ),
        );
      },
      home: AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: showLaunch
              ? const NexoraLaunchScreen(key: ValueKey('brand-launch'))
              : widget.configurationMissing || _backendFailed
                  ? const _ConfigurationScreen(key: ValueKey('configuration'))
                  : const NexoraAuthGate(key: ValueKey('application')),
        ),
      ),
    );
  }
}

/// Brand-owned launch styling. It is deliberately independent of app themes.
class NexoraLaunchScreen extends StatelessWidget {
  const NexoraLaunchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF000000),
      body: Center(child: _NexoraLaunchMark()),
    );
  }
}

class _NexoraLaunchMark extends StatefulWidget {
  const _NexoraLaunchMark();

  @override
  State<_NexoraLaunchMark> createState() => _NexoraLaunchMarkState();
}

class _NexoraLaunchMarkState extends State<_NexoraLaunchMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..forward();

  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  late final Animation<double> _scale = Tween<double>(
    begin: 0.78,
    end: 1,
  ).animate(CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutBack,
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
        child: Image.asset(
          'assets/brand/nexora-mark.jpg',
          width: 220,
          height: 220,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stack) => const Text(
            'NEXORA',
            style: TextStyle(
              color: Color(0xFFF5F7FC),
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: 5.2,
            ),
          ),
        ),
      ),
    );
  }
}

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
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
                SizedBox(height: 16),
                Text(
                  'NEXORA could not connect to its application services. '
                  'Please check your connection and reload.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
}
