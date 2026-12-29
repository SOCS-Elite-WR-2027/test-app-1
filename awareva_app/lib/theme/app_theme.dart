import 'package:material_ui/material_ui.dart';

import 'design_tokens.dart';

/// Brand palette: modern blue-violet identity with crisp neutral surfaces.
abstract final class AppColors {
  // Core blue-violet brand palette.
  static const brandIndigoDeep = Color(0xFF1E1B4B);
  static const brandIndigo = Color(0xFF3730A3);
  static const brandPrimary = Color(0xFF4F46E5);
  static const brandViolet = Color(0xFF7C3AED);
  static const brandVioletBright = Color(0xFFA78BFA);
  static const brandLavender = Color(0xFFEDE9FE);

  // Legacy-named surface & accent tokens mapped to the blue-violet system.
  static const navy = Color(0xFF312E81);
  static const navyDeep = Color(0xFF18153E);
  static const navySoft = Color(0xFF4338CA);
  static const navySurface = Color(0xFF231F54);

  // Accents.
  static const teal = Color(0xFF4F46E5);
  static const tealBright = Color(0xFFA78BFA);
  static const gold = Color(0xFF7C3AED);
  static const goldSoft = Color(0xFFDDD6FE);

  // Status colors (accessible on both light and dark surfaces).
  static const success = Color(0xFF1F8B58);
  static const warning = Color(0xFFB77900);
  static const danger = Color(0xFFC93737);
  static const info = Color(0xFF2563EB);

  // Neutral surfaces for light and dark modes.
  static const lightBackground = Color(0xFFF5F6FC);
  static const lightSurface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF13112B);
  static const inkMuted = Color(0xFF4B496B);
  static const lightOutline = Color(0xFFD5D4EB);

  static const darkText = Color(0xFFECEBFA);
  static const darkTextMuted = Color(0xFFC4C2E0);
  static const darkOutline = Color(0xFF3F3B78);
}

abstract final class AppTheme {
  static const seed = AppColors.brandPrimary;

  static TextTheme _buildTextTheme(Color primary, Color muted) {
    return TextTheme(
      displaySmall: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w800,
        height: 1.15,
        letterSpacing: -0.25,
        color: primary,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.22,
        letterSpacing: -0.15,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: primary,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: primary,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: primary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: primary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: muted,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: 0.1,
        color: primary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: 0.2,
        color: primary,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: 0.5,
        color: muted,
      ),
    );
  }

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.brandIndigo,
      onPrimary: Colors.white,
      secondary: AppColors.brandPrimary,
      onSecondary: Colors.white,
      tertiary: AppColors.brandViolet,
      onTertiary: Colors.white,
      surface: AppColors.lightSurface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkMuted,
      outline: AppColors.inkMuted,
      outlineVariant: AppColors.lightOutline,
      error: AppColors.danger,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      textTheme: _buildTextTheme(AppColors.ink, AppColors.inkMuted),
      scaffoldBackgroundColor: AppColors.lightBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.brandIndigo,
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: AppColors.lightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadii.pill)),
        ),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.lightSurface,
        indicatorColor: AppColors.brandPrimary.withValues(alpha: 0.16),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static ThemeData get dark {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.brandVioletBright,
      onPrimary: AppColors.brandIndigoDeep,
      secondary: AppColors.brandLavender,
      onSecondary: AppColors.brandIndigoDeep,
      tertiary: AppColors.goldSoft,
      onTertiary: AppColors.brandIndigoDeep,
      surface: AppColors.navySurface,
      onSurface: AppColors.darkText,
      onSurfaceVariant: AppColors.darkTextMuted,
      outline: AppColors.darkTextMuted,
      outlineVariant: AppColors.darkOutline,
      error: const Color(0xFFF87171),
      onError: AppColors.brandIndigoDeep,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      textTheme: _buildTextTheme(AppColors.darkText, AppColors.darkTextMuted),
      scaffoldBackgroundColor: AppColors.navyDeep,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.navyDeep,
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: AppColors.navySurface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadii.xl)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadii.pill)),
        ),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.navy,
        indicatorColor: AppColors.brandVioletBright.withValues(alpha: 0.25),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
