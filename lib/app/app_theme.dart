import 'package:material_ui/material_ui.dart';

/// ALOUNI palette: deep emerald, Islamic gold, ivory and soft dark surfaces.
class AppColors {
  AppColors._();

  static const Color emerald = Color(0xFF0B6B4F);
  static const Color deepEmerald = Color(0xFF064E3B);
  static const Color gold = Color(0xFFC9A24B);
  static const Color softGold = Color(0xFFE8D5A3);
  static const Color ivory = Color(0xFFFBF7EE);
  static const Color darkBackground = Color(0xFF0D1411);
  static const Color darkSurface = Color(0xFF16211C);
  static const Color darkSurfaceHigh = Color(0xFF1E2C26);
}

class AppTheme {
  AppTheme._();

  static const String uiFont = 'Tajawal';
  static const String quranFont = 'AmiriQuran';

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.emerald,
          brightness: brightness,
        ).copyWith(
          primary: dark ? const Color(0xFF58C9A0) : AppColors.emerald,
          onPrimary: dark ? const Color(0xFF00382A) : Colors.white,
          primaryContainer: dark
              ? AppColors.deepEmerald
              : const Color(0xFFD5EFE4),
          secondary: dark ? AppColors.softGold : const Color(0xFF8A6D1F),
          tertiary: AppColors.gold,
          surface: dark ? AppColors.darkBackground : AppColors.ivory,
          surfaceContainerHighest: dark
              ? AppColors.darkSurfaceHigh
              : const Color(0xFFF1EBDD),
          surfaceContainerLow: dark ? AppColors.darkSurface : Colors.white,
        );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: uiFont,
      scaffoldBackgroundColor: scheme.surface,
    );
    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: uiFont,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? AppColors.darkSurface : Colors.white,
        indicatorColor: scheme.primaryContainer,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: uiFont,
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide.none,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
