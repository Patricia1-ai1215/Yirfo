import '../ui/app_material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

abstract final class AppTheme {
  static ThemeData get light => _createTheme(Brightness.light);
  static ThemeData get dark => _createTheme(Brightness.dark);

  static ThemeData _createTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: isDark ? AppColors.tealDark : AppColors.teal,
      onPrimary: isDark ? const Color(0xFF003733) : Colors.white,
      primaryContainer: isDark ? AppColors.teal : const Color(0xFFCCFBF1),
      onPrimaryContainer: isDark
          ? const Color(0xFFCCFBF1)
          : const Color(0xFF003733),
      secondary: isDark ? const Color(0xFFACCDC8) : const Color(0xFF466460),
      onSecondary: isDark ? const Color(0xFF173532) : Colors.white,
      secondaryContainer: isDark
          ? const Color(0xFF283D3A)
          : const Color(0xFFD9E5E2),
      onSecondaryContainer: isDark
          ? const Color(0xFFD9E5E2)
          : const Color(0xFF1E3532),
      error: isDark ? const Color(0xFFF87171) : AppColors.cancelled,
      onError: isDark ? const Color(0xFF450A0A) : Colors.white,
      errorContainer: isDark
          ? const Color(0xFF7F1D1D)
          : const Color(0xFFFEE2E2),
      onErrorContainer: isDark
          ? const Color(0xFFFEE2E2)
          : const Color(0xFF7F1D1D),
      surface: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      onSurface: isDark ? AppColors.darkText : AppColors.lightText,
      surfaceContainerHighest: isDark
          ? AppColors.darkSurfaceHigh
          : const Color(0xFFE2E8F0),
      outline: isDark ? const Color(0xFF7A8A88) : const Color(0xFF6E7977),
      outlineVariant: isDark ? AppColors.darkOutline : AppColors.lightOutline,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: isDark
          ? AppColors.lightBackground
          : const Color(0xFF2D3130),
      onInverseSurface: isDark ? AppColors.lightText : const Color(0xFFEEF1F0),
      inversePrimary: isDark ? AppColors.teal : AppColors.tealDark,
      surfaceTint: isDark ? AppColors.tealDark : AppColors.teal,
    );
    final platformTextTheme = ThemeData(brightness: brightness).textTheme;
    final textTheme = platformTextTheme
        .copyWith(
          displayLarge: platformTextTheme.displayLarge?.copyWith(
            fontSize: 36,
            height: 1.15,
            letterSpacing: -0.6,
          ),
          displayMedium: platformTextTheme.displayMedium?.copyWith(
            fontSize: 30,
            height: 1.18,
            letterSpacing: -0.4,
          ),
          displaySmall: platformTextTheme.displaySmall?.copyWith(
            fontSize: 26,
            height: 1.2,
            letterSpacing: -0.2,
          ),
          headlineLarge: platformTextTheme.headlineLarge?.copyWith(
            fontSize: 24,
            height: 1.2,
            letterSpacing: -0.2,
          ),
          headlineMedium: platformTextTheme.headlineMedium?.copyWith(
            fontSize: 21,
            height: 1.22,
          ),
          headlineSmall: platformTextTheme.headlineSmall?.copyWith(
            fontSize: 19,
            height: 1.25,
          ),
          titleLarge: platformTextTheme.titleLarge?.copyWith(
            fontSize: 17,
            height: 1.3,
          ),
          titleMedium: platformTextTheme.titleMedium?.copyWith(
            fontSize: 15,
            height: 1.3,
          ),
          titleSmall: platformTextTheme.titleSmall?.copyWith(
            fontSize: 13,
            height: 1.3,
          ),
          bodyLarge: platformTextTheme.bodyLarge?.copyWith(
            fontSize: 14,
            height: 1.4,
          ),
          bodyMedium: platformTextTheme.bodyMedium?.copyWith(
            fontSize: 13,
            height: 1.4,
          ),
          bodySmall: platformTextTheme.bodySmall?.copyWith(
            fontSize: 12,
            height: 1.35,
          ),
          labelLarge: platformTextTheme.labelLarge?.copyWith(
            fontSize: 13,
            height: 1.3,
          ),
          labelMedium: platformTextTheme.labelMedium?.copyWith(
            fontSize: 12,
            height: 1.3,
          ),
          labelSmall: platformTextTheme.labelSmall?.copyWith(
            fontSize: 11,
            height: 1.3,
          ),
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.darkBackground : Colors.white,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.sm),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(AppSpacing.primaryButtonHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.sm),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
