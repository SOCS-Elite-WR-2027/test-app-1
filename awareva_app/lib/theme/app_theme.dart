import 'package:material_ui/material_ui.dart';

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
  static const teal = Color(0xFF6366F1);
  static const tealBright = Color(0xFFA78BFA);
  static const gold = Color(0xFF8B5CF6);
  static const goldSoft = Color(0xFFDDD6FE);

  // Status colors.
  static const success = Color(0xFF2E9E6B);
  static const warning = Color(0xFFE0A100);
  static const danger = Color(0xFFD64545);
  static const info = Color(0xFF3B82F6);

  // Neutral surfaces for light mode.
  static const lightBackground = Color(0xFFF5F6FC);
  static const lightSurface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF13112B);
}

abstract final class AppTheme {
  static const seed = AppColors.brandPrimary;

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.navy,
          onPrimary: Colors.white,
          secondary: AppColors.teal,
          onSecondary: Colors.white,
          tertiary: AppColors.gold,
          onTertiary: AppColors.navyDeep,
          surface: AppColors.lightSurface,
          onSurface: AppColors.ink,
          error: AppColors.danger,
        ),
        scaffoldBackgroundColor: AppColors.lightBackground,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: const CardThemeData(
          elevation: 0,
          color: AppColors.lightSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
        ),
        dividerTheme: DividerThemeData(
          color: AppColors.navy.withValues(alpha: 0.12),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: AppColors.lightSurface,
          indicatorColor: AppColors.teal.withValues(alpha: 0.18),
        ),
      );

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.tealBright,
          onPrimary: AppColors.navyDeep,
          secondary: AppColors.teal,
          onSecondary: AppColors.navyDeep,
          tertiary: AppColors.goldSoft,
          onTertiary: AppColors.navyDeep,
          surface: AppColors.navySurface,
          onSurface: const Color(0xFFE6EDF7),
          error: AppColors.danger,
        ),
        scaffoldBackgroundColor: AppColors.navyDeep,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.navyDeep,
          foregroundColor: Colors.white,
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: const CardThemeData(
          elevation: 0,
          color: AppColors.navySurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
        ),
        dividerTheme: DividerThemeData(
          color: Colors.white.withValues(alpha: 0.12),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: AppColors.navy,
          indicatorColor: AppColors.tealBright,
        ),
      );
}
