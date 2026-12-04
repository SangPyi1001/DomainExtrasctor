import 'package:material_ui/material_ui.dart';

/// Central color palette for the Domain Extractor app.
///
/// Built around a Dark Navy + Neon Cyan identity with supporting accent
/// colors. All colors are Material-compatible [Color] values.
class AppColors {
  AppColors._();

  // ---- Brand palette ----

  /// Primary neon cyan accent.
  static const Color neonCyan = Color(0xFF00E5FF);

  /// Bright cyan highlight (gradients / glows).
  static const Color neonCyanBright = Color(0xFF66F0FF);

  /// Deep navy background.
  static const Color navyDark = Color(0xFF0A0E21);

  /// Slightly lighter navy surface.
  static const Color navySurface = Color(0xFF12172E);

  /// Elevated navy card surface.
  static const Color navyCard = Color(0xFF181E3A);

  /// Subtle violet accent used in gradients.
  static const Color violetAccent = Color(0xFF6C5CE7);

  // ---- Semantic colors ----

  /// Success green.
  static const Color success = Color(0xFF2ED573);

  /// Warning amber.
  static const Color warning = Color(0xFFF9A825);

  /// Error red.
  static const Color error = Color(0xFFFF5252);

  // ---- Grays / neutrals ----

  static const Color textPrimary = Color(0xFFEAF0FF);
  static const Color textSecondary = Color(0xFF9AA5C0);
  static const Color textTertiary = Color(0xFF6B7490);

  /// The glassmorphism highlight (semi-transparent white).
  static const Color glassHighlight = Color(0x14FFFFFF);

  /// The glassmorphism border.
  static const Color glassBorder = Color(0x24FFFFFF);
}
