import 'package:material_ui/material_ui.dart';

/// Central visual tokens for the NEXORA premium interface.
abstract final class NexoraDesignTokens {
  static const black = Color(0xFF000000);
  static const background = Color(0xFF000000);
  static const secondaryBackground = Color(0xFF080808);
  static const card = Color(0xFF101010);
  static const elevated = Color(0xFF171717);
  static const accent = Color(0xFFC9A96E);
  static const accentHighlight = Color(0xFFE5D3AC);
  static const textPrimary = Color(0xFFE5D3AC);
  static const textSecondary = Color(0xFFC9A96E);
  static const textMuted = Color(0xFFAA8D5B);
  static const border = Color(0xFF6D572F);

  // Compatibility aliases used by existing feature screens.
  static const navy = secondaryBackground;
  static const charcoal = card;
  static const darkSurface = card;
  static const darkRaised = elevated;
  static const silver = accentHighlight;
  static const softWhite = textPrimary;
  static const electricBlue = accent;
  static const violet = accentHighlight;
  static const darkMutedText = textSecondary;

  static const lightBackground = Color(0xFFF7F6F3);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightRaised = Color(0xFFF0EEE9);
  static const lightText = Color(0xFF191919);
  static const mutedText = Color(0xFF595959);

  static const spacing4 = 4.0;
  static const spacing8 = 8.0;
  static const spacing12 = 12.0;
  static const spacing16 = 16.0;
  static const spacing24 = 24.0;
  static const spacing32 = 32.0;
  static const radiusSmall = 12.0;
  static const radiusMedium = 18.0;
  static const radiusLarge = 24.0;
  static const motionFast = Duration(milliseconds: 160);
  static const motionStandard = Duration(milliseconds: 240);
}
