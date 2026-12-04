import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Builds the [ThemeData] instances for the app.
///
/// Exposes light, dark, and system theme selection. Styling is kept subtle and
/// professional: an emphasis on navy/cyan identity in dark mode, and a clean
/// light theme with the same cyan primary.
class AppTheme {
  AppTheme._();

  /// The app's light theme (computed once for performance — `ColorScheme.fromSeed`
  /// is expensive, so we cache the result instead of rebuilding per access).
  static final ThemeData light = _buildLight();

  /// The app's dark theme (also cached).
  static final ThemeData dark = _buildDark();

  static ThemeData _buildLight() {
    final ColorScheme scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.neonCyan,
          brightness: Brightness.light,
        ).copyWith(
          primary: const Color(0xFF008B9A),
          onPrimary: Colors.white,
          secondary: AppColors.violetAccent,
        );

    return _base(scheme);
  }

  static ThemeData _buildDark() {
    final ColorScheme scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.neonCyan,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.neonCyan,
          onPrimary: AppColors.navyDark,
          secondary: AppColors.violetAccent,
          surface: AppColors.navySurface,
          onSurface: AppColors.textPrimary,
        );

    return _base(scheme);
  }

  static ThemeData _base(ColorScheme scheme) {
    final bool isDark = scheme.brightness == Brightness.dark;

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark
          ? AppColors.navyDark
          : const Color(0xFFF4F6FB),
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.navyDark : Colors.white,
        foregroundColor: isDark
            ? AppColors.textPrimary
            : const Color(0xFF1A1A2E),
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: isDark ? AppColors.navyCard : Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      textTheme: _textTheme(isDark),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? AppColors.navySurface : Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.neonCyan.withValues(alpha: 0.16),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isDark ? AppColors.textSecondary : const Color(0xFF4A5070),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? AppColors.navyCard : const Color(0xFF1A1A2E),
        contentTextStyle: TextStyle(color: AppColors.textPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static TextTheme _textTheme(bool isDark) {
    final Color primary = isDark
        ? AppColors.textPrimary
        : const Color(0xFF1A1A2E);
    final Color secondary = isDark
        ? AppColors.textSecondary
        : const Color(0xFF5A607A);

    return TextTheme(
      headlineLarge: TextStyle(
        color: primary,
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
      ),
      headlineMedium: TextStyle(
        color: primary,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        color: primary,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: TextStyle(
        color: primary,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        color: primary,
        fontSize: 16,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: TextStyle(
        color: secondary,
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: TextStyle(
        color: primary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: TextStyle(
        color: secondary,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}
