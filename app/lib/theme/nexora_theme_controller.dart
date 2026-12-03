import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum NexoraThemeKind { defaultTheme, go, myTheme, premium }

class NexoraThemeController extends ChangeNotifier {
  NexoraThemeController._();
  static final NexoraThemeController instance = NexoraThemeController._();

  static const _themeKey = 'nexora.selected_theme';
  static const _accentKey = 'nexora.my_theme_accent';
  static const _lightKey = 'nexora.my_theme_light';

  NexoraThemeKind _selected = NexoraThemeKind.defaultTheme;
  int _myAccent = 0xFF6578F6;
  bool _myThemeLight = false;

  NexoraThemeKind get selected => _selected;
  int get myAccent => _myAccent;
  bool get myThemeLight => _myThemeLight;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_themeKey);
    final parsed = NexoraThemeKind.values.where((v) => v.name == saved);
    _selected = parsed.isEmpty ? NexoraThemeKind.defaultTheme : parsed.first;
    _myAccent = prefs.getInt(_accentKey) ?? 0xFF6578F6;
    _myThemeLight = prefs.getBool(_lightKey) ?? false;

    // Paid themes remain locked until a server-verified entitlement service
    // is connected. A locally edited preference must never grant access.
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

  Future<void> setMyThemeLight(bool light) async {
    _myThemeLight = light;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lightKey, light);
    if (_selected == NexoraThemeKind.myTheme) notifyListeners();
  }

  ThemeData get themeData {
    final isMyTheme = _selected == NexoraThemeKind.myTheme;
    final brightness = isMyTheme && _myThemeLight
        ? Brightness.light
        : Brightness.dark;
    final seed = isMyTheme ? Color(_myAccent) : const Color(0xFF6578F6);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: brightness == Brightness.dark
          ? const Color(0xFF10131B)
          : const Color(0xFFF5F6FA),
      appBarTheme: AppBarTheme(
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xFF10131B)
            : const Color(0xFFF5F6FA),
        foregroundColor: scheme.onSurface,
      ),
    );
  }
}
