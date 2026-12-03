import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'nexora_design_tokens.dart';

enum NexoraThemeKind { defaultTheme, go, myTheme, premium }

class NexoraThemeController extends ChangeNotifier {
  NexoraThemeController._();
  static final NexoraThemeController instance = NexoraThemeController._();

  static const _themeKey = 'nexora.selected_theme';
  static const _accentKey = 'nexora.my_theme_accent';
  static const _lightKey = 'nexora.color_mode_light';

  NexoraThemeKind _selected = NexoraThemeKind.defaultTheme;
  int _myAccent = 0xFF8293FF;
  bool _isLight = false;

  NexoraThemeKind get selected => _selected;
  int get myAccent => _myAccent;
  bool get isLight => _isLight;
  bool get myThemeLight => _isLight;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_themeKey);
    final parsed = NexoraThemeKind.values.where((v) => v.name == saved);
    _selected = parsed.isEmpty ? NexoraThemeKind.defaultTheme : parsed.first;
    _myAccent = prefs.getInt(_accentKey) ?? 0xFF8293FF;
    _isLight = prefs.getBool(_lightKey) ?? false;

    // Paid themes remain locked until a server-verified entitlement service
    // is connected. A local preference can never grant paid access.
    if (_selected == NexoraThemeKind.go ||
        _selected == NexoraThemeKind.premium) {
      _selected = NexoraThemeKind.defaultTheme;
      await prefs.setString(_themeKey, _selected.name);
    }
    notifyListeners();
  }

  Future<bool> select(NexoraThemeKind theme) async {
    if (theme == NexoraThemeKind.go || theme == NexoraThemeKind.premium) {
      return false;
    }
    _selected = theme;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, theme.name);
    notifyListeners();
    return true;
  }

  Future<void> setMyAccent(int colorValue) async {
    _myAccent = colorValue;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_accentKey, colorValue);
    if (_selected == NexoraThemeKind.myTheme) notifyListeners();
  }

  Future<void> setLightMode(bool light) async {
    _isLight = light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lightKey, light);
    notifyListeners();
  }

  Future<void> setMyThemeLight(bool light) => setLightMode(light);

  ThemeData get themeData {
    final accent = _selected == NexoraThemeKind.myTheme
      ? Color(_myAccent)
      : (_isLight ? const Color(0xFF3159C8) : NexoraDesignTokens.electricBlue);
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: _isLight ? Brightness.light : Brightness.dark,
    ).copyWith(
      primary: accent,
      secondary: _isLight ? const Color(0xFF6655A8) : NexoraDesignTokens.violet,
      surface: _isLight ? NexoraDesignTokens.lightSurface : NexoraDesignTokens.darkSurface,
      onSurface: _isLight ? NexoraDesignTokens.lightText : NexoraDesignTokens.softWhite,
      onSurfaceVariant: _isLight ? NexoraDesignTokens.mutedText : NexoraDesignTokens.darkMutedText,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: _isLight ? Brightness.light : Brightness.dark,
      colorScheme: scheme,
      textTheme: (_isLight ? ThemeData.light().textTheme : ThemeData.dark().textTheme)
          .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
          .copyWith(
            bodyLarge: (_isLight ? ThemeData.light().textTheme.bodyLarge : ThemeData.dark().textTheme.bodyLarge)
                ?.copyWith(fontWeight: FontWeight.w600),
            bodyMedium: (_isLight ? ThemeData.light().textTheme.bodyMedium : ThemeData.dark().textTheme.bodyMedium)
                ?.copyWith(fontWeight: FontWeight.w600),
            labelLarge: (_isLight ? ThemeData.light().textTheme.labelLarge : ThemeData.dark().textTheme.labelLarge)
                ?.copyWith(fontWeight: FontWeight.w700),
            labelMedium: (_isLight ? ThemeData.light().textTheme.labelMedium : ThemeData.dark().textTheme.labelMedium)
                ?.copyWith(fontWeight: FontWeight.w700),
            bodySmall: (_isLight ? ThemeData.light().textTheme.bodySmall : ThemeData.dark().textTheme.bodySmall)
                ?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
            labelSmall: (_isLight ? ThemeData.light().textTheme.labelSmall : ThemeData.dark().textTheme.labelSmall)
                ?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700),
            titleSmall: (_isLight ? ThemeData.light().textTheme.titleSmall : ThemeData.dark().textTheme.titleSmall)
                ?.copyWith(fontWeight: FontWeight.w700),
            titleMedium: (_isLight ? ThemeData.light().textTheme.titleMedium : ThemeData.dark().textTheme.titleMedium)
                ?.copyWith(fontWeight: FontWeight.w700),
            titleLarge: (_isLight ? ThemeData.light().textTheme.titleLarge : ThemeData.dark().textTheme.titleLarge)
                ?.copyWith(fontWeight: FontWeight.w800),
            headlineSmall: (_isLight ? ThemeData.light().textTheme.headlineSmall : ThemeData.dark().textTheme.headlineSmall)
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
      scaffoldBackgroundColor: _isLight
        ? NexoraDesignTokens.lightBackground
        : NexoraDesignTokens.black,
      dividerColor: _isLight ? const Color(0xFFDCE2EC) : const Color(0xFF2A3448),
      appBarTheme: AppBarTheme(
        backgroundColor: _isLight
          ? NexoraDesignTokens.lightBackground
          : NexoraDesignTokens.black,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NexoraDesignTokens.radiusMedium),
          side: BorderSide(
            color: _isLight ? const Color(0xFFE2E7EF) : const Color(0xFF273247),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _isLight ? const Color(0xFFFFFFFF) : NexoraDesignTokens.charcoal,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NexoraDesignTokens.radiusSmall),
        ),
      ),
    );
  }
}
