import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Modern consumer design tokens inspired by Airbnb, Hinge, Strava & Luma.
/// Clean, breathable surfaces, soft diffused elevation, confident typography,
/// and a single warm sporty brand accent.
class AppColors {
  // Surfaces
  static const Color bgCanvas = Color(0xFFF7F7F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF1F2F5);
  static const Color surfaceWarm = Color(0xFFFAF7F3);

  // Dividers & Hairlines
  static const Color hairline = Color(0xFFE6E8EC);
  static const Color border = Color(0xFFDCDFE5);

  // Typography
  static const Color textPrimary = Color(0xFF141519);
  static const Color textSecondary = Color(0xFF5E636E);
  static const Color textTertiary = Color(0xFF9399A6);

  // Brand & Semantic Accents
  static const Color brand = Color(0xFFFF5A36); // Warm Strava/Airbnb Coral
  static const Color brandSoft = Color(0xFFFFF0EC);
  static const Color brandDark = Color(0xFFE04422);

  static const Color matchGreen = Color(0xFF0E8A5F); // Shared-hobby Sage Emerald
  static const Color matchGreenSoft = Color(0xFFE7F6F0);

  static const Color indigo = Color(0xFF4F46E5); // Spark / Prompt Reply
  static const Color indigoSoft = Color(0xFFEEF0FF);

  static const Color amber = Color(0xFFD97706);
  static const Color amberSoft = Color(0xFFFEF3C7);

  static const Color danger = Color(0xFFE11D48);

  // Curated warm editorial avatar gradients (zero harsh neon)
  static const List<List<Color>> avatarGradients = [
    [Color(0xFFFF6B4A), Color(0xFFFF9A62)], // Sunset Coral
    [Color(0xFF0F9B6C), Color(0xFF34C79B)], // Court Emerald
    [Color(0xFF3B6EF6), Color(0xFF689BFF)], // Sky Cobalt
    [Color(0xFF7C4DFF), Color(0xFFA78BFA)], // Dusk Iris
    [Color(0xFFE84C88), Color(0xFFFF82B2)], // Rose Berry
    [Color(0xFFEA8C1E), Color(0xFFF6B73C)], // Golden Hour
    [Color(0xFF0E7490), Color(0xFF22B8CF)], // Ocean Teal
  ];

  static const List<String> avatarPaletteHex = [
    '#FF6B4A',
    '#0F9B6C',
    '#3B6EF6',
    '#7C4DFF',
    '#E84C88',
    '#EA8C1E',
    '#0E7490',
  ];

  static List<Color> gradientForSeed(String seed, {String? preferredHex}) {
    if (preferredHex != null && preferredHex.startsWith('#')) {
      final idx = avatarPaletteHex.indexWhere(
        (h) => h.toLowerCase() == preferredHex.toLowerCase(),
      );
      if (idx >= 0) return avatarGradients[idx];
    }
    if (seed.isEmpty) return avatarGradients.first;
    final hash = seed.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return avatarGradients[hash % avatarGradients.length];
  }

  static Color fromHex(String? hex, {Color fallback = brand}) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    final clean = hex.trim().replaceFirst('#', '');
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }

  // Soft Apple / Airbnb card shadow
  static List<BoxShadow> get cardShadow => const [
        BoxShadow(
          color: Color(0x0D0F172A),
          blurRadius: 24,
          offset: Offset(0, 8),
        ),
        BoxShadow(
          color: Color(0x060F172A),
          blurRadius: 6,
          offset: Offset(0, 2),
        ),
      ];

  static List<BoxShadow> get subtleShadow => const [
        BoxShadow(
          color: Color(0x0A0F172A),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ];
}

class AppTheme {
  static ThemeData get consumerLightTheme {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bgCanvas,
      colorScheme: const ColorScheme.light(
        primary: AppColors.brand,
        secondary: AppColors.matchGreen,
        tertiary: AppColors.indigo,
        surface: AppColors.surface,
        onPrimary: Colors.white,
        onSurface: AppColors.textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bgCanvas,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.hairline,
        thickness: 1,
        space: 1,
      ),
      // Soft filled borderless inputs like Hinge, Uber & Airbnb
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceSubtle,
        labelStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
        hintStyle: const TextStyle(
          color: AppColors.textTertiary,
          fontWeight: FontWeight.w400,
          fontSize: 14.5,
        ),
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              const BorderSide(color: AppColors.textPrimary, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.border, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static ThemeData get darkTheme => consumerLightTheme;
}
