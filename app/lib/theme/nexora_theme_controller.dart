import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'nexora_design_tokens.dart';

enum NexoraThemeKind { defaultTheme, go, myTheme, premium, diamond, gold, obsidian, aurora }

class NexoraThemeController extends ChangeNotifier {
  NexoraThemeController._();
  static final NexoraThemeController instance = NexoraThemeController._();

  static const _themeKey = 'nexora.selected_theme';
  static const _accentKey = 'nexora.my_theme_accent';
  static const _lightKey = 'nexora.color_mode_light';
  static const _wallpaperKey = 'nexora.app_wallpaper_base64';

  NexoraThemeKind _selected = NexoraThemeKind.defaultTheme;
  int _myAccent = 0xFFC9A96E;
  bool _isLight = false;
  Uint8List? _wallpaperBytes;
  final Set<String> _unlockedThemeKeys = <String>{};

  static const premiumThemeKeys = <NexoraThemeKind, String>{
    NexoraThemeKind.diamond: 'theme:diamond',
    NexoraThemeKind.gold: 'theme:gold',
    NexoraThemeKind.obsidian: 'theme:obsidian',
    NexoraThemeKind.aurora: 'theme:aurora',
  };

  bool isUnlocked(NexoraThemeKind theme) =>
      !premiumThemeKeys.containsKey(theme) ||
      _unlockedThemeKeys.contains(premiumThemeKeys[theme]);

  NexoraThemeKind get selected => _selected;
  int get myAccent => _myAccent;
  bool get isLight => _isLight;
  bool get myThemeLight => _isLight;
  bool get hasWallpaper => _wallpaperBytes != null;
  Uint8List? get wallpaperBytes => _wallpaperBytes;
  bool get isLightAppearance => premiumThemeKeys.containsKey(_selected)
      ? _selected == NexoraThemeKind.diamond
      : _isLight;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_themeKey);
    final parsed = NexoraThemeKind.values.where((v) => v.name == saved);
    _selected = parsed.isEmpty ? NexoraThemeKind.defaultTheme : parsed.first;
    _myAccent = prefs.getInt(_accentKey) ?? 0xFFC9A96E;
    _isLight = prefs.getBool(_lightKey) ?? false;
    _wallpaperBytes = null;
    final savedWallpaper = prefs.getString(_wallpaperKey);
    if (savedWallpaper != null && savedWallpaper.isNotEmpty) {
      try {
        _wallpaperBytes = base64Decode(savedWallpaper);
      } catch (_) {
        _wallpaperBytes = null;
        await prefs.remove(_wallpaperKey);
      }
    }
    await refreshEntitlements();

    // Paid themes remain locked until a server-verified store entitlement exists.
    if (!isUnlocked(_selected)) {
      _selected = NexoraThemeKind.defaultTheme;
      await prefs.setString(_themeKey, _selected.name);
    }
    notifyListeners();
  }

  Future<void> refreshEntitlements() async {
    _unlockedThemeKeys.clear();
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;
      final rows = await Supabase.instance.client.from('store_entitlements')
        .select('entitlement_key,starts_at,ends_at')
        .eq('user_id', user.id).isFilter('revoked_at', null);
      final now = DateTime.now().toUtc();
      for (final row in rows) {
        final starts = DateTime.tryParse(row['starts_at']?.toString() ?? '');
        final ends = DateTime.tryParse(row['ends_at']?.toString() ?? '');
        if (starts != null && starts.isAfter(now)) continue;
        if (ends != null && !ends.isAfter(now)) continue;
        final key = row['entitlement_key']?.toString();
        if (key != null) _unlockedThemeKeys.add(key);
      }
    } catch (_) {
      _unlockedThemeKeys.clear();
    }
  }

  Future<bool> select(NexoraThemeKind theme) async {
    if (!isUnlocked(theme) || theme == NexoraThemeKind.go || theme == NexoraThemeKind.premium) {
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

  Future<void> setWallpaperBytes(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > 1500 * 1024) {
      throw ArgumentError('Wallpaper must be smaller than 1.5 MB after compression.');
    }
    final saved = Uint8List.fromList(bytes);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_wallpaperKey, base64Encode(saved));
    _wallpaperBytes = saved;
    notifyListeners();
  }

  Future<void> clearWallpaper() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_wallpaperKey);
    _wallpaperBytes = null;
    notifyListeners();
  }

  ThemeData get themeData {
    final premiumAccents = <NexoraThemeKind, Color>{
      NexoraThemeKind.diamond: const Color(0xFF8FBDE8),
      NexoraThemeKind.gold: NexoraDesignTokens.accent,
      NexoraThemeKind.obsidian: NexoraDesignTokens.accentHighlight,
      NexoraThemeKind.aurora: const Color(0xFF62D6C6),
    };
    final premiumSurfaces = <NexoraThemeKind, Color>{
      NexoraThemeKind.diamond: const Color(0xFFF1F6FC),
      NexoraThemeKind.gold: NexoraDesignTokens.secondaryBackground,
      NexoraThemeKind.obsidian: NexoraDesignTokens.secondaryBackground,
      NexoraThemeKind.aurora: const Color(0xFF0B1720),
    };
    final isPremiumLight = _selected == NexoraThemeKind.diamond;
    final lightAppearance = premiumThemeKeys.containsKey(_selected)
      ? isPremiumLight : _isLight;
    final accent = premiumAccents[_selected] ?? (_selected == NexoraThemeKind.myTheme
      ? Color(_myAccent)
      : (lightAppearance ? const Color(0xFF8A6735) : NexoraDesignTokens.accent));
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: lightAppearance ? Brightness.light : Brightness.dark,
    ).copyWith(
      primary: accent,
      secondary: lightAppearance ? const Color(0xFF8A6735) : NexoraDesignTokens.accentHighlight,
      tertiary: lightAppearance ? const Color(0xFF72572F) : NexoraDesignTokens.accent,
      surface: premiumSurfaces[_selected] ?? (lightAppearance ? NexoraDesignTokens.lightSurface : NexoraDesignTokens.card),
      surfaceContainerLowest: lightAppearance ? Colors.white : NexoraDesignTokens.background,
      surfaceContainerLow: lightAppearance ? NexoraDesignTokens.lightBackground : NexoraDesignTokens.secondaryBackground,
      surfaceContainer: lightAppearance ? NexoraDesignTokens.lightRaised : NexoraDesignTokens.card,
      surfaceContainerHigh: lightAppearance ? NexoraDesignTokens.lightRaised : NexoraDesignTokens.elevated,
      surfaceContainerHighest: lightAppearance ? const Color(0xFFE8E5DF) : NexoraDesignTokens.elevated,
      outline: lightAppearance ? const Color(0xFFD4D0C8) : NexoraDesignTokens.border,
      outlineVariant: lightAppearance ? const Color(0xFFE6E2DA) : NexoraDesignTokens.border,
      onSurface: lightAppearance ? NexoraDesignTokens.lightText : NexoraDesignTokens.softWhite,
      onSurfaceVariant: lightAppearance ? NexoraDesignTokens.mutedText : NexoraDesignTokens.darkMutedText,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      brightness: lightAppearance ? Brightness.light : Brightness.dark,
      colorScheme: scheme,
      textTheme: (lightAppearance ? ThemeData.light().textTheme : ThemeData.dark().textTheme)
          .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
          .copyWith(
            bodyLarge: (lightAppearance ? ThemeData.light().textTheme.bodyLarge : ThemeData.dark().textTheme.bodyLarge)
                ?.copyWith(fontSize: 15, height: 1.45, fontWeight: FontWeight.w600),
            bodyMedium: (lightAppearance ? ThemeData.light().textTheme.bodyMedium : ThemeData.dark().textTheme.bodyMedium)
                ?.copyWith(fontSize: 15, height: 1.45, fontWeight: FontWeight.w600),
            labelLarge: (lightAppearance ? ThemeData.light().textTheme.labelLarge : ThemeData.dark().textTheme.labelLarge)
                ?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
            labelMedium: (lightAppearance ? ThemeData.light().textTheme.labelMedium : ThemeData.dark().textTheme.labelMedium)
                ?.copyWith(fontSize: 12, fontWeight: FontWeight.w700),
            bodySmall: (lightAppearance ? ThemeData.light().textTheme.bodySmall : ThemeData.dark().textTheme.bodySmall)
                ?.copyWith(fontSize: 13, height: 1.4, color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
            labelSmall: (lightAppearance ? ThemeData.light().textTheme.labelSmall : ThemeData.dark().textTheme.labelSmall)
                ?.copyWith(fontSize: 12, color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700),
            titleSmall: (lightAppearance ? ThemeData.light().textTheme.titleSmall : ThemeData.dark().textTheme.titleSmall)
                ?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
            titleMedium: (lightAppearance ? ThemeData.light().textTheme.titleMedium : ThemeData.dark().textTheme.titleMedium)
                ?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
            titleLarge: (lightAppearance ? ThemeData.light().textTheme.titleLarge : ThemeData.dark().textTheme.titleLarge)
                ?.copyWith(fontSize: 21, fontWeight: FontWeight.w800),
            headlineSmall: (lightAppearance ? ThemeData.light().textTheme.headlineSmall : ThemeData.dark().textTheme.headlineSmall)
                ?.copyWith(fontSize: 24, fontWeight: FontWeight.w800),
            headlineMedium: (lightAppearance ? ThemeData.light().textTheme.headlineMedium : ThemeData.dark().textTheme.headlineMedium)
                ?.copyWith(fontSize: 26, fontWeight: FontWeight.w800),
            headlineLarge: (lightAppearance ? ThemeData.light().textTheme.headlineLarge : ThemeData.dark().textTheme.headlineLarge)
                ?.copyWith(fontSize: 30, fontWeight: FontWeight.w800),
          ),
      scaffoldBackgroundColor: _wallpaperBytes != null
          ? Colors.transparent
          : (premiumSurfaces[_selected] ?? (lightAppearance
              ? NexoraDesignTokens.lightBackground
              : NexoraDesignTokens.black)),
      dividerColor: lightAppearance ? const Color(0xFFE6E2DA) : NexoraDesignTokens.border,
      iconTheme: IconThemeData(color: lightAppearance ? const Color(0xFF595959) : NexoraDesignTokens.textSecondary),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        backgroundColor: lightAppearance ? const Color(0xFF8A6735) : NexoraDesignTokens.accent,
        foregroundColor: const Color(0xFF080808),
        minimumSize: const Size(44, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 48),
        side: BorderSide(color: lightAppearance ? const Color(0xFFD4D0C8) : NexoraDesignTokens.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      )),
      appBarTheme: AppBarTheme(
        backgroundColor: premiumSurfaces[_selected] ?? (lightAppearance
          ? NexoraDesignTokens.lightBackground
          : NexoraDesignTokens.black),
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
            color: lightAppearance ? const Color(0xFFE6E2DA) : NexoraDesignTokens.border,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightAppearance ? const Color(0xFFFFFFFF) : NexoraDesignTokens.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NexoraDesignTokens.radiusSmall),
          borderSide: BorderSide(color: lightAppearance ? const Color(0xFFD4D0C8) : NexoraDesignTokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NexoraDesignTokens.radiusSmall),
          borderSide: BorderSide(color: lightAppearance ? const Color(0xFFD4D0C8) : NexoraDesignTokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(NexoraDesignTokens.radiusSmall),
          borderSide: BorderSide(color: accent, width: 1.6),
        ),
      ),
    );
  }
}
